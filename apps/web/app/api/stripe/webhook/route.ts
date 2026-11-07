import { createServiceClient, type Database } from '@over-learn/db';
import type Stripe from 'stripe';
import { stripeWebhookSecret } from '@/lib/env';
import { getStripe } from '@/lib/stripe';

/**
 * LE WEBHOOK STRIPE : le seul écrivain de `subscriptions`.
 *
 * Quatre précautions, et chacune a sa raison.
 *
 * 1. SIGNATURE VÉRIFIÉE. Sans cela, n'importe qui connaissant l'URL
 *    s'accorderait un abonnement en envoyant un faux événement.
 *
 * 2. ON NE CROIT PAS LA CHARGE UTILE. Stripe ne garantit pas l'ORDRE de
 *    livraison : un « abonnement supprimé » peut arriver avant le
 *    « checkout terminé » qui l'a précédé. Écrire l'état porté par
 *    l'événement rouvrirait alors l'accès d'un compte résilié. On relit donc
 *    systématiquement l'abonnement chez Stripe et on écrit CET état — celui
 *    de maintenant, pas celui d'un instantané qui a voyagé.
 *
 * 3. L'ÉVÉNEMENT N'EST MARQUÉ TRAITÉ QU'APRÈS SUCCÈS. Le marquer avant
 *    reviendrait à perdre définitivement un paiement dès qu'une écriture
 *    échoue : Stripe ne rejoue pas ce qu'on a dit avoir traité.
 *
 * 4. TOUTE ERREUR REND 500. Un 200 est une quittance : Stripe arrête de
 *    rejouer. Mieux vaut une erreur visible et un rejeu qu'un silence et un
 *    compte payé sans accès.
 */
export const dynamic = 'force-dynamic';

type SubscriptionStatus = Database['public']['Enums']['subscription_status'];

const HANDLED: Stripe.Event.Type[] = [
  'checkout.session.completed',
  'customer.subscription.created',
  'customer.subscription.updated',
  'customer.subscription.deleted',
];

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

/** L'identifiant d'abonnement porté par l'événement, quel que soit son type. */
function subscriptionIdOf(event: Stripe.Event): string | null {
  if (event.type === 'checkout.session.completed') {
    const session = event.data.object;
    return typeof session.subscription === 'string' ? session.subscription : null;
  }
  const subscription = event.data.object as Stripe.Subscription;
  return subscription.id;
}

/** Le compte concerné : porté par la session, ou par les métadonnées. */
function parentIdOf(event: Stripe.Event, subscription: Stripe.Subscription): string | null {
  if (event.type === 'checkout.session.completed') {
    const session = event.data.object;
    return session.client_reference_id ?? session.metadata?.parent_id ?? null;
  }
  return subscription.metadata?.parent_id ?? null;
}

export async function POST(request: Request): Promise<Response> {
  const stripe = getStripe();
  const secret = stripeWebhookSecret();

  // Stripe non configuré : 503, pas 200. Un 200 ferait croire à Stripe que
  // l'événement est traité, et il ne le renverrait jamais.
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
    // Pas de détail dans la réponse : un message précis aiderait surtout celui
    // qui essaie de forger une signature.
    return new Response('invalid signature', { status: 400 });
  }

  if (!HANDLED.includes(event.type)) {
    return new Response('ignored', { status: 200 });
  }

  const service = createServiceClient();

  // Déjà traité ? On répond 200 sans rien réécrire. La lecture est faite
  // AVANT le travail, l'écriture de la trace APRÈS : un rejeu simultané
  // repasserait donc par l'écriture, qui est idempotente de toute façon
  // puisqu'elle écrit l'état relu chez Stripe.
  const { data: already, error: lookupError } = await service
    .from('stripe_events')
    .select('id')
    .eq('id', event.id)
    .maybeSingle();

  if (lookupError) {
    return new Response('event lookup failed', { status: 500 });
  }

  if (already) {
    return new Response('already handled', { status: 200 });
  }

  const subscriptionId = subscriptionIdOf(event);

  // Une session de paiement sans abonnement (paiement unique, session
  // abandonnée) n'a rien à écrire ici, et ce n'est pas une erreur.
  if (!subscriptionId) {
    const { error } = await service
      .from('stripe_events')
      .insert({ id: event.id, type: event.type });
    if (error) return new Response('event record failed', { status: 500 });
    return new Response('no subscription', { status: 200 });
  }

  // L'ÉTAT DE MAINTENANT, relu à la source.
  let subscription: Stripe.Subscription;
  try {
    subscription = await stripe.subscriptions.retrieve(subscriptionId);
  } catch {
    return new Response('subscription retrieve failed', { status: 500 });
  }

  const parentId = parentIdOf(event, subscription);
  if (!parentId) {
    const { error } = await service
      .from('stripe_events')
      .insert({ id: event.id, type: event.type });
    if (error) return new Response('event record failed', { status: 500 });
    return new Response('no parent', { status: 200 });
  }

  const item = subscription.items.data[0];

  const { error: writeError } = await service.from('subscriptions').upsert(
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

  if (writeError) {
    // L'événement n'est PAS marqué traité : Stripe rejouera, et le compte
    // finira par être à jour.
    return new Response('subscription write failed', { status: 500 });
  }

  const { error: recordError } = await service
    .from('stripe_events')
    .insert({ id: event.id, type: event.type });

  // L'abonnement est écrit ; seule la trace a échoué. Rendre 500 fait rejouer,
  // et le rejeu réécrira le même état relu chez Stripe : sans effet de bord.
  if (recordError) {
    return new Response('event record failed', { status: 500 });
  }

  return new Response('ok', { status: 200 });
}
