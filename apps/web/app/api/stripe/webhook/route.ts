import { createServiceClient, type Database } from '@over-learn/db';
import type Stripe from 'stripe';
import { stripeWebhookSecret } from '@/lib/env';
import { getStripe } from '@/lib/stripe';

/**
 * LE WEBHOOK STRIPE : le seul écrivain de `subscriptions`.
 *
 * Trois précautions, et chacune a sa raison.
 *
 * 1. SIGNATURE VÉRIFIÉE. Sans cela, n'importe qui connaissant l'URL
 *    s'accorderait un abonnement en envoyant un faux événement.
 *
 * 2. IDEMPOTENCE. Stripe rejoue ses événements, parfois des heures plus tard.
 *    Un « abonnement annulé » rejoué après une reprise fermerait l'accès d'un
 *    compte en règle. L'identifiant d'événement est donc enregistré, et un
 *    rejeu ne fait rien.
 *
 * 3. CORPS BRUT. La signature porte sur les octets envoyés : relire le JSON
 *    puis le re-sérialiser invaliderait la vérification.
 *
 * Écriture avec la clé de service, parce que la RLS interdit toute écriture
 * cliente sur cette table — y compris la nôtre.
 */
export const dynamic = 'force-dynamic';

const HANDLED: Stripe.Event.Type[] = [
  'checkout.session.completed',
  'customer.subscription.created',
  'customer.subscription.updated',
  'customer.subscription.deleted',
];

type SubscriptionStatus = Database['public']['Enums']['subscription_status'];

function statusOf(status: Stripe.Subscription.Status): SubscriptionStatus {
  switch (status) {
    case 'active':
      return 'active';
    case 'trialing':
      return 'trialing';
    case 'past_due':
    case 'unpaid':
      return 'past_due';
    case 'canceled':
      return 'canceled';
    default:
      return 'incomplete';
  }
}

const seconds = (value: number | null | undefined): string | null =>
  typeof value === 'number' ? new Date(value * 1000).toISOString() : null;

export async function POST(request: Request): Promise<Response> {
  const stripe = getStripe();
  const secret = stripeWebhookSecret();

  // Stripe non configuré : on répond 503 plutôt que 200. Un 200 ferait croire
  // à Stripe que l'événement est traité, et il ne le renverrait jamais.
  if (!stripe || !secret) {
    return new Response('stripe not configured', { status: 503 });
  }

  const signature = request.headers.get('stripe-signature');
  if (!signature) return new Response('missing signature', { status: 400 });

  const payload = await request.text();

  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(payload, signature, secret);
  } catch {
    // Pas de détail dans la réponse : un message d'erreur précis aiderait
    // surtout celui qui essaie de forger une signature.
    return new Response('invalid signature', { status: 400 });
  }

  if (!HANDLED.includes(event.type)) {
    return new Response('ignored', { status: 200 });
  }

  const service = createServiceClient();

  // Idempotence : la clé primaire fait le travail, sans course entre deux
  // livraisons simultanées du même événement.
  const { error: seen } = await service
    .from('stripe_events')
    .insert({ id: event.id, type: event.type });

  if (seen) {
    return new Response('already handled', { status: 200 });
  }

  if (event.type === 'checkout.session.completed') {
    const session = event.data.object;
    const parentId = session.client_reference_id ?? session.metadata?.parent_id;
    if (!parentId) return new Response('no parent', { status: 200 });

    await service.from('subscriptions').upsert(
      {
        parent_id: parentId,
        stripe_customer_id: typeof session.customer === 'string' ? session.customer : null,
        stripe_subscription_id:
          typeof session.subscription === 'string' ? session.subscription : null,
        status: 'active',
      },
      { onConflict: 'parent_id' },
    );

    return new Response('ok', { status: 200 });
  }

  const subscription = event.data.object as Stripe.Subscription;
  const parentId = subscription.metadata?.parent_id;
  if (!parentId) return new Response('no parent', { status: 200 });

  const item = subscription.items.data[0];

  await service.from('subscriptions').upsert(
    {
      parent_id: parentId,
      stripe_customer_id: typeof subscription.customer === 'string' ? subscription.customer : null,
      stripe_subscription_id: subscription.id,
      status: statusOf(subscription.status),
      price_lookup_key: item?.price.lookup_key ?? null,
      current_period_end: seconds(item?.current_period_end),
      cancel_at: seconds(subscription.cancel_at),
      trial_end: seconds(subscription.trial_end),
    },
    { onConflict: 'parent_id' },
  );

  return new Response('ok', { status: 200 });
}
