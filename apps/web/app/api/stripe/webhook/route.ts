import { after } from 'next/server';
import { createServiceClient, type SupabaseClient } from '@over-learn/db';
import type Stripe from 'stripe';
import { stripeWebhookSecret } from '@/lib/env';
import { getStripe } from '@/lib/stripe';
import {
  settleCancellationsQuietly,
  subscriptionOfCharge,
  subscriptionOfInvoice,
  syncSubscription,
} from '@/lib/subscription';

/**
 * LE WEBHOOK STRIPE.
 *
 * Cinq précautions, et chacune a sa raison.
 *
 * 1. SIGNATURE VÉRIFIÉE. Sans cela, n'importe qui connaissant l'URL
 *    s'accorderait un abonnement en envoyant un faux événement.
 *
 * 2. ON NE CROIT PAS LA CHARGE UTILE. Stripe ne garantit pas l'ORDRE de
 *    livraison : on relit l'abonnement chez Stripe et on écrit CET état.
 *
 * 3. LA LECTURE LA PLUS RÉCENTE L'EMPORTE. Deux événements traités en même temps
 *    peuvent finir dans le désordre : la base refuse une lecture plus ancienne que
 *    celle qu'elle a déjà (ADR 0098).
 *
 * 4. L'ÉVÉNEMENT N'EST MARQUÉ TRAITÉ QU'APRÈS SUCCÈS. Le marquer avant
 *    reviendrait à perdre définitivement un paiement dès qu'une écriture
 *    échoue : Stripe ne rejoue pas ce qu'on a dit avoir traité.
 *
 * 5. TOUTE ERREUR REND 500. Un 200 est une quittance : Stripe arrête de
 *    rejouer. Un compte effacé n'est pas une erreur : sa suppression est inscrite en
 *    base, et la résiliation avec. Un compte INCONNU n'est pas un compte effacé : rien
 *    n'est résilié, et l'équipe est prévenue.
 */
export const dynamic = 'force-dynamic';

const HANDLED: Stripe.Event.Type[] = [
  'checkout.session.completed',
  'customer.subscription.created',
  'customer.subscription.updated',
  'customer.subscription.deleted',
  'customer.subscription.paused',
  'customer.subscription.resumed',
  // Payé, refusé, rendu : l'abonnement lui-même peut ne pas changer (ADR 0099).
  'invoice.paid',
  'invoice.payment_failed',
  'charge.refunded',
];

/** L'abonnement dont parle l'événement, et le compte que nomme une session. */
async function subjectOf(
  stripe: Stripe,
  event: Stripe.Event,
): Promise<{ subscription: string | null; parent: string | null }> {
  if (event.type === 'invoice.paid' || event.type === 'invoice.payment_failed') {
    return {
      subscription: await subscriptionOfInvoice(stripe, event.data.object.id),
      parent: null,
    };
  }
  if (event.type === 'charge.refunded') {
    return { subscription: await subscriptionOfCharge(stripe, event.data.object), parent: null };
  }
  if (event.type === 'checkout.session.completed') {
    const session = event.data.object;
    return {
      subscription:
        typeof session.subscription === 'string'
          ? session.subscription
          : (session.subscription?.id ?? null),
      parent: session.client_reference_id ?? session.metadata?.parent_id ?? null,
    };
  }
  return { subscription: (event.data.object as Stripe.Subscription).id, parent: null };
}

/** Deux livraisons simultanées du même événement laissent une seule trace. */
async function record(service: SupabaseClient, event: Stripe.Event, note: string) {
  const { error } = await service
    .from('stripe_events')
    .upsert({ id: event.id, type: event.type }, { onConflict: 'id', ignoreDuplicates: true });
  return error
    ? new Response('event record failed', { status: 500 })
    : new Response(note, { status: 200 });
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

  const { data: already, error: lookupError } = await service
    .from('stripe_events')
    .select('id')
    .eq('id', event.id)
    .maybeSingle();

  if (lookupError) return new Response('event lookup failed', { status: 500 });
  if (already) return new Response('already handled', { status: 200 });

  let subscription: string | null;
  let result: string;
  try {
    const subject = await subjectOf(stripe, event);
    subscription = subject.subscription;
    // Une session, une facture ou un paiement sans abonnement n'a rien à écrire ici, et
    // ce n'est pas une erreur.
    if (!subscription) return await record(service, event, 'no subscription');
    ({ result } = await syncSubscription(stripe, service, subscription, subject.parent));
  } catch {
    return new Response('subscription sync failed', { status: 500 });
  }

  if (result === 'unlinked') {
    console.error('[paiement] abonnement sans compte', { subscription });
  }

  // Le compte a été effacé ici : la résiliation est inscrite, et faite sans attendre.
  if (result === 'deleted') await settleCancellationsQuietly();
  // Sinon, l'occasion de reprendre ce qui attendrait, une fois Stripe servi.
  else after(settleCancellationsQuietly);

  return record(service, event, result);
}
