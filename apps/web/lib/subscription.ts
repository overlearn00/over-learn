import 'server-only';
import { createServiceClient, type Json, type SupabaseClient } from '@over-learn/db';
import type Stripe from 'stripe';
import { getStripe } from '@/lib/stripe';

/**
 * L'ABONNEMENT D'UNE FAMILLE, côté serveur (ADR 0098).
 *
 * Ce module parle à Stripe ; les règles sont en base. Trois d'entre elles expliquent
 * l'ordre des lignes ci-dessous :
 *
 *   1. LE TICKET D'ABORD. `stripe_sync_ticket` se prend avant de lire Stripe, et
 *      `apply_stripe_subscription` refuse une lecture plus ancienne que celle déjà
 *      écrite. Lire d'abord rendrait le ticket inutile.
 *   2. FERMER AVANT DE COMPTER. Les sessions de paiement ouvertes sont fermées, puis les
 *      abonnements sont listés. Dans l'autre ordre, une session payée entre les deux
 *      créerait un abonnement que personne n'a vu.
 *   3. LE VERROU SE VÉRIFIE À LA FIN. Une session créée par un appel qui a perdu le
 *      verrou, ou dont le compte vient d'être effacé, est refermée aussitôt.
 *
 * Toute panne de Stripe ou de la base se lève : c'est l'appelant qui la dit.
 */

type Service = SupabaseClient;
type ApplyResult = 'applied' | 'stale' | 'no_parent' | 'unlinked' | 'ignored';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/iu;

/** Un contrat que Stripe peut encore prélever, ou reprendre. */
const LIVE = new Set<string>(['active', 'trialing', 'past_due', 'unpaid', 'paused']);
/** Payé : il se résilie pour la fin de la période. Les autres s'arrêtent tout de suite. */
const PAID = new Set<string>(['active', 'trialing']);

const iso = (seconds: number | null | undefined): string | null =>
  typeof seconds === 'number' ? new Date(seconds * 1000).toISOString() : null;

const idOf = (value: string | { id: string } | null | undefined): string | null =>
  typeof value === 'string' ? value : (value?.id ?? null);

function isMissing(cause: unknown): boolean {
  return (cause as { code?: string } | null)?.code === 'resource_missing';
}

/** Ce que la base retient d'un abonnement. */
function facts(subscription: Stripe.Subscription): Json {
  const item = subscription.items.data[0];
  const unit = item?.price.unit_amount;
  const periodEnd = item?.current_period_end ?? null;
  return {
    id: subscription.id,
    customer: idOf(subscription.customer),
    status: subscription.status,
    created: iso(subscription.created),
    price_lookup_key: item?.price.lookup_key ?? null,
    plan_code: subscription.metadata?.plan_code || item?.price.metadata?.plan_code || null,
    amount_cents: typeof unit === 'number' ? unit * (item?.quantity ?? 1) : null,
    currency: item?.price.currency ?? null,
    billing_interval: item?.price.recurring?.interval ?? null,
    current_period_end: iso(periodEnd),
    cancel_at: iso(
      subscription.cancel_at ?? (subscription.cancel_at_period_end ? periodEnd : null),
    ),
    trial_end: iso(subscription.trial_end),
  };
}

async function takeTicket(service: Service): Promise<number> {
  const { data, error } = await service.rpc('stripe_sync_ticket');
  if (error) throw error;
  return data;
}

async function apply(
  service: Service,
  ticket: number,
  subscription: Stripe.Subscription,
  parentId: string | null,
): Promise<ApplyResult> {
  const named = parentId ?? subscription.metadata?.parent_id ?? '';
  const { data, error } = await service.rpc('apply_stripe_subscription', {
    p_ticket: ticket,
    // Sans compte nommé, la base cherche par le client Stripe.
    p_parent_id: (UUID.test(named) ? named : null) as string,
    p_subscription: facts(subscription),
  });
  if (error) throw error;
  return data as ApplyResult;
}

/** Relire un abonnement chez Stripe et l'écrire, si rien de plus récent ne l'est déjà. */
export async function syncSubscription(
  stripe: Stripe,
  service: Service,
  subscriptionId: string,
  parentId: string | null,
): Promise<{ result: ApplyResult; subscription: Stripe.Subscription }> {
  const ticket = await takeTicket(service);
  const subscription = await stripe.subscriptions.retrieve(subscriptionId);
  return { result: await apply(service, ticket, subscription, parentId), subscription };
}

/** Tous les abonnements d'un client Stripe. Client inconnu de Stripe : aucun. */
async function subscriptionsOf(stripe: Stripe, customer: string): Promise<Stripe.Subscription[]> {
  try {
    return await stripe.subscriptions
      .list({ customer, status: 'all', limit: 100 })
      .autoPagingToArray({ limit: 1000 });
  } catch (cause) {
    if (isMissing(cause)) return [];
    throw cause;
  }
}

/** Ferme les paiements ouverts. `false` : l'un d'eux vient d'être payé. */
async function closeOpenSessions(stripe: Stripe, customer: string): Promise<boolean> {
  let open: Stripe.Checkout.Session[];
  try {
    open = await stripe.checkout.sessions
      .list({ customer, status: 'open', limit: 100 })
      .autoPagingToArray({ limit: 1000 });
  } catch (cause) {
    if (isMissing(cause)) return true;
    throw cause;
  }

  let paid = false;
  for (const session of open) {
    try {
      await stripe.checkout.sessions.expire(session.id);
    } catch (cause) {
      // Plus ouverte : expirée entre-temps, ou payée. Stripe tranche.
      const now = await stripe.checkout.sessions.retrieve(session.id);
      if (now.status === 'open') throw cause;
      if (now.status === 'complete') paid = true;
    }
  }
  return !paid;
}

// ------------------------------------------------------------- ouvrir un paiement
export interface CheckoutRequest {
  parentId: string;
  email: string | null;
  priceId: string;
  planCode: string;
  successUrl: string;
  cancelUrl: string;
}

export type CheckoutAnswer =
  { url: string } | { refused: 'billing.already' | 'billing.checkout.busy' | 'billing.pending' };

interface Claim {
  token: string;
  customer: string | null;
  others: string[];
}

export async function openCheckout(
  stripe: Stripe,
  service: Service,
  request: CheckoutRequest,
): Promise<CheckoutAnswer> {
  const { parentId } = request;
  const { data, error } = await service.rpc('claim_checkout', { p_parent_id: parentId });
  if (error) throw error;
  if (!data) return { refused: 'billing.checkout.busy' };
  const claim = data as unknown as Claim;

  let held = true;
  const release = async (): Promise<boolean> => {
    held = false;
    const finished = await service.rpc('finish_checkout', {
      p_parent_id: parentId,
      p_token: claim.token,
    });
    if (finished.error) throw finished.error;
    return finished.data === true;
  };

  try {
    for (const customer of [claim.customer, ...claim.others]) {
      if (!customer) continue;
      if (!(await closeOpenSessions(stripe, customer))) return { refused: 'billing.pending' };

      const ticket = await takeTicket(service);
      let holding = false;
      for (const subscription of await subscriptionsOf(stripe, customer)) {
        if (LIVE.has(subscription.status)) {
          await apply(service, ticket, subscription, parentId);
          holding = true;
        } else if (subscription.status === 'incomplete') {
          // Un premier paiement jamais abouti. Il ne doit pas pouvoir s'activer à côté
          // du nouveau ; relu juste avant, pour ne pas arrêter un contrat qui vient de
          // l'être.
          const fresh = await stripe.subscriptions.retrieve(subscription.id);
          if (fresh.status === 'incomplete') await stripe.subscriptions.cancel(fresh.id);
          else if (LIVE.has(fresh.status)) return { refused: 'billing.pending' };
        }
      }
      if (holding) return { refused: 'billing.already' };
    }

    const customer = await usableCustomer(stripe, service, claim, request);
    if (!customer) return { refused: 'billing.checkout.busy' };

    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      customer,
      line_items: [{ price: request.priceId, quantity: 1 }],
      success_url: request.successUrl,
      cancel_url: request.cancelUrl,
      // Une heure, et non vingt-quatre : un paiement oublié dans un onglet se ferme seul.
      expires_at: Math.floor(Date.now() / 1000) + 3600,
      // Le lien entre le paiement et le compte.
      client_reference_id: parentId,
      metadata: { parent_id: parentId },
      // Aucun essai ici : le seul essai gratuit est celui du compte.
      subscription_data: { metadata: { parent_id: parentId, plan_code: request.planCode } },
    });

    if (!(await release())) {
      await stripe.checkout.sessions.expire(session.id);
      return { refused: 'billing.checkout.busy' };
    }
    if (!session.url) throw new Error('Session de paiement sans adresse.');
    return { url: session.url };
  } finally {
    // Une panne a déjà sa raison : rendre le verrou ne doit pas la remplacer.
    if (held) await release().catch(() => false);
  }
}

/** Le client Stripe de ce parent, créé s'il manque ou si Stripe ne le connaît plus. */
async function usableCustomer(
  stripe: Stripe,
  service: Service,
  claim: Claim,
  { parentId, email }: CheckoutRequest,
): Promise<string | null> {
  if (claim.customer) {
    try {
      const known = await stripe.customers.retrieve(claim.customer);
      if (!known.deleted) return known.id;
    } catch (cause) {
      if (!isMissing(cause)) throw cause;
    }
  }

  const created = await stripe.customers.create({
    ...(email ? { email } : {}),
    metadata: { parent_id: parentId },
  });
  const { data, error } = await service.rpc('attach_stripe_customer', {
    p_parent_id: parentId,
    p_token: claim.token,
    p_customer: created.id,
  });
  if (error || data !== true) {
    // Le verrou est perdu ou le compte effacé : ce client ne servira à personne.
    await stripe.customers.del(created.id);
    if (error) throw error;
    return null;
  }
  return created.id;
}

// ------------------------------------------------------------------- résilier
/** Les clients Stripe d'un parent. */
async function customersOf(service: Service, parentId: string): Promise<string[]> {
  const [owner, contracts] = await Promise.all([
    service.from('stripe_customers').select('stripe_customer_id').eq('parent_id', parentId),
    service.from('stripe_subscriptions').select('stripe_customer_id').eq('parent_id', parentId),
  ]);
  if (owner.error) throw owner.error;
  if (contracts.error) throw contracts.error;
  const ids = [...owner.data, ...contracts.data].map((row) => row.stripe_customer_id);
  return [...new Set(ids.filter((id): id is string => id !== null))];
}

/**
 * RÉSILIER, à la demande du parent. Tous ses contrats, lus chez Stripe et non en base.
 *
 * Une période payée va jusqu'à son terme. Un contrat impayé s'arrête tout de suite : il
 * n'y a rien à faire durer, et Stripe continuerait d'essayer la carte.
 */
export async function cancelContract(
  stripe: Stripe,
  service: Service,
  parentId: string,
): Promise<'scheduled' | 'stopped' | 'none'> {
  let outcome: 'scheduled' | 'stopped' | 'none' = 'none';
  for (const customer of await customersOf(service, parentId)) {
    await closeOpenSessions(stripe, customer);
    for (const subscription of await subscriptionsOf(stripe, customer)) {
      const paid = PAID.has(subscription.status);
      if (!paid && !LIVE.has(subscription.status) && subscription.status !== 'incomplete') continue;

      const ticket = await takeTicket(service);
      const ending = subscription.cancel_at !== null || subscription.cancel_at_period_end;
      const after = !paid
        ? await stripe.subscriptions.cancel(subscription.id)
        : ending
          ? await stripe.subscriptions.retrieve(subscription.id)
          : await stripe.subscriptions.update(subscription.id, { cancel_at_period_end: true });
      await apply(service, ticket, after, parentId);
      if (paid) outcome = 'scheduled';
      else if (outcome === 'none') outcome = 'stopped';
    }
  }
  return outcome;
}

/** Revenir sur une résiliation programmée. `false` : le contrat est déjà terminé. */
export async function resumeContract(
  stripe: Stripe,
  service: Service,
  subscriptionId: string,
  parentId: string,
): Promise<boolean> {
  const current = await stripe.subscriptions.retrieve(subscriptionId);
  if (!PAID.has(current.status)) return false;
  const ticket = await takeTicket(service);
  const after = await stripe.subscriptions.update(
    subscriptionId,
    current.cancel_at_period_end ? { cancel_at_period_end: false } : { cancel_at: '' },
  );
  await apply(service, ticket, after, parentId);
  return true;
}

// --------------------------------------------------- comptes effacés : rattrapage
/** Arrête tout ce qu'un client Stripe peut encore payer. */
async function stopEverything(stripe: Stripe, customer: string): Promise<void> {
  await closeOpenSessions(stripe, customer);
  for (const subscription of await subscriptionsOf(stripe, customer)) {
    if (!LIVE.has(subscription.status) && subscription.status !== 'incomplete') continue;
    try {
      await stripe.subscriptions.cancel(subscription.id);
    } catch (cause) {
      // Déjà arrêté entre la lecture et l'ordre : c'est ce qu'on voulait.
      const now = await stripe.subscriptions.retrieve(subscription.id);
      if (now.status !== 'canceled' && now.status !== 'incomplete_expired') throw cause;
    }
  }
}

/**
 * LES RÉSILIATIONS EN ATTENTE. Appelée juste après une suppression sur le site, à chaque
 * événement de Stripe, et par la tâche planifiée : une application supprime un compte
 * sans passer par le site.
 *
 * Un échec ne se perd pas : la demande reste en base, et l'administration la voit.
 */
export async function settleCancellations(
  stripe: Stripe,
  service: Service,
  limit = 10,
): Promise<{ done: number; failed: number }> {
  const { data, error } = await service.rpc('claim_stripe_cancellations', { p_limit: limit });
  if (error) throw error;

  let done = 0;
  let failed = 0;
  for (const customer of data) {
    try {
      await stopEverything(stripe, customer);
      const removed = await service
        .from('stripe_cancellations')
        .delete()
        .eq('stripe_customer_id', customer);
      if (removed.error) throw removed.error;
      done += 1;
    } catch (cause) {
      failed += 1;
      // Le code de l'erreur, jamais son message : il peut citer une adresse.
      const reason = (cause as { code?: string; type?: string } | null) ?? {};
      const code = reason.code ?? reason.type ?? 'unknown';
      console.error('[paiement] résiliation à reprendre', { customer, code });
      await service
        .from('stripe_cancellations')
        .update({ last_error: code })
        .eq('stripe_customer_id', customer);
    }
  }
  return { done, failed };
}

/** La même chose, pour un écran qui ne doit ni attendre une panne ni la montrer. */
export async function settleCancellationsQuietly(): Promise<void> {
  try {
    const stripe = getStripe();
    if (stripe) await settleCancellations(stripe, createServiceClient());
  } catch (cause) {
    console.error('[paiement] rattrapage impossible', {
      code: (cause as { code?: string } | null)?.code ?? 'unknown',
    });
  }
}
