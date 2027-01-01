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
 *   4. DANS LE DOUTE, ON N'ANNULE RIEN. Un client Stripe peut porter, par erreur, le
 *      contrat d'une autre famille : on ne touche qu'aux contrats qui nomment ce parent,
 *      ou à ceux que la base lui connaît. Un compte effacé ne se devine pas, il est
 *      inscrit en base par sa suppression.
 *
 * Toute panne de Stripe ou de la base se lève : c'est l'appelant qui la dit.
 */

type Service = SupabaseClient;
type ApplyResult = 'applied' | 'stale' | 'deleted' | 'unlinked';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/iu;

/** Un contrat que Stripe peut encore prélever, ou reprendre. */
const LIVE = new Set<string>(['active', 'trialing', 'past_due', 'unpaid', 'paused']);
/** Payé : il se résilie pour la fin de la période. Les autres s'arrêtent tout de suite. */
const PAID = new Set<string>(['active', 'trialing']);
/** Ce qui peut encore coûter, premier paiement inachevé compris. */
const stoppable = (status: string) => LIVE.has(status) || status === 'incomplete';

const iso = (seconds: number | null | undefined): string | null =>
  typeof seconds === 'number' ? new Date(seconds * 1000).toISOString() : null;

const idOf = (value: string | { id: string } | null | undefined): string | null =>
  typeof value === 'string' ? value : (value?.id ?? null);

function isMissing(cause: unknown): boolean {
  return (cause as { code?: string } | null)?.code === 'resource_missing';
}

/** Les factures réglées d'un abonnement, les plus récentes d'abord. Certaines à zéro. */
async function paidInvoices(stripe: Stripe, subscription: string): Promise<Stripe.Invoice[]> {
  return (await stripe.invoices.list({ subscription, status: 'paid', limit: 12 })).data;
}

interface Payments {
  invoices: Stripe.Invoice[];
  /** Fin de la dernière période payée. */
  paidUntil: number | null;
  /** Le dernier paiement a été rendu en entier. */
  refunded: boolean;
}

/**
 * CE QUI EST PAYÉ (ADR 0099). L'abonnement ne le dit pas : sa période avance dès que la
 * facture part, payée ou non. Ce sont les factures payées qui font foi.
 */
async function paymentsOf(stripe: Stripe, subscriptionId: string): Promise<Payments> {
  const invoices = await paidInvoices(stripe, subscriptionId);

  // La fin de la période d'abonnement que couvre chaque facture. Un prorata, ou un achat à
  // part, n'en couvre aucune : il n'ouvre rien, et le rendre ne ferme rien.
  const covering = invoices.flatMap((invoice) => {
    const ends = invoice.lines.data
      .filter(({ parent }) => parent?.subscription_item_details?.proration === false)
      .map(({ period }) => period.end);
    return ends.length > 0 ? [{ invoice, end: Math.max(...ends) }] : [];
  });
  if (covering.length === 0) return { invoices, paidUntil: null, refunded: false };

  const paidUntil = Math.max(...covering.map(({ end }) => end));
  // Rendue, seulement si rien d'autre ne couvre cette même période. Une période offerte
  // n'a rien à rendre.
  const given = await Promise.all(
    covering
      .filter(({ end }) => end === paidUntil)
      .map(({ invoice }) => (invoice.amount_paid > 0 ? isRefunded(stripe, invoice.id) : false)),
  );
  return { invoices, paidUntil, refunded: given.every(Boolean) };
}

async function isRefunded(stripe: Stripe, invoice: string): Promise<boolean> {
  const { data } = await stripe.invoicePayments.list({ invoice, status: 'paid', limit: 10 });
  const given = await Promise.all(
    data.map(async ({ payment }) => {
      const intent = idOf(payment.payment_intent);
      const charge = intent
        ? (await stripe.paymentIntents.retrieve(intent, { expand: ['latest_charge'] }))
            .latest_charge
        : (payment.charge ?? null);
      return typeof charge === 'string'
        ? (await stripe.charges.retrieve(charge)).refunded
        : charge?.refunded === true;
    }),
  );
  return given.length > 0 && given.every(Boolean);
}

/** L'abonnement d'une facture. Relue chez Stripe : l'événement porte la version du compte. */
export async function subscriptionOfInvoice(stripe: Stripe, id: string): Promise<string | null> {
  const invoice = await stripe.invoices.retrieve(id);
  return idOf(invoice.parent?.subscription_details?.subscription);
}

/** L'abonnement que réglait un paiement. Un paiement sans facture n'en a pas. */
export async function subscriptionOfCharge(
  stripe: Stripe,
  charge: Stripe.Charge,
): Promise<string | null> {
  const intent = idOf(charge.payment_intent);
  if (!intent) return null;
  const { data } = await stripe.invoicePayments.list({
    payment: { type: 'payment_intent', payment_intent: intent },
    limit: 1,
  });
  const invoice = idOf(data[0]?.invoice);
  return invoice ? subscriptionOfInvoice(stripe, invoice) : null;
}

/** Ce que la base retient d'un abonnement. */
function facts(
  subscription: Stripe.Subscription,
  { invoices, paidUntil, refunded }: Payments,
): Json {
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
    // L'argent reçu, et quand : ce qui arrive après une suppression est à rendre.
    paid: invoices
      .filter(({ amount_paid }) => amount_paid > 0)
      .map(({ id, status_transitions }) => ({ id, at: iso(status_transitions.paid_at) })),
    paid_until: iso(paidUntil),
    refunded,
  };
}

async function takeTicket(service: Service): Promise<number> {
  const { data, error } = await service.rpc('stripe_sync_ticket');
  if (error) throw error;
  return data;
}

async function apply(
  stripe: Stripe,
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
    p_subscription: facts(subscription, await paymentsOf(stripe, subscription.id)),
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
  return { result: await apply(stripe, service, ticket, subscription, parentId), subscription };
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

/** Un abonnement précis. Inconnu de Stripe : rien. */
async function contract(stripe: Stripe, id: string): Promise<Stripe.Subscription | null> {
  try {
    return await stripe.subscriptions.retrieve(id);
  } catch (cause) {
    if (isMissing(cause)) return null;
    throw cause;
  }
}

/** Les contrats d'UN parent : ceux de son client qui ne nomment personne d'autre, et ceux
 *  que la base lui connaît ailleurs. */
async function contractsOf(
  stripe: Stripe,
  parentId: string,
  customer: string | null,
  known: string[],
): Promise<Stripe.Subscription[]> {
  const own = (customer ? await subscriptionsOf(stripe, customer) : []).filter(
    ({ id, metadata }) => known.includes(id) || (metadata?.parent_id || parentId) === parentId,
  );
  const elsewhere = await Promise.all(
    known.filter((id) => !own.some((one) => one.id === id)).map((id) => contract(stripe, id)),
  );
  return [...own, ...elsewhere.filter((one) => one !== null)];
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
  /** Ses contrats attachés à un autre client Stripe. */
  contracts: string[];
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
    if (claim.customer && !(await closeOpenSessions(stripe, claim.customer))) {
      return { refused: 'billing.pending' };
    }

    const ticket = await takeTicket(service);
    let holding = false;
    for (const subscription of await contractsOf(
      stripe,
      parentId,
      claim.customer,
      claim.contracts,
    )) {
      if (LIVE.has(subscription.status)) {
        await apply(stripe, service, ticket, subscription, parentId);
        holding = true;
      } else if (subscription.status === 'incomplete') {
        // Un premier paiement jamais abouti. Il ne doit pas pouvoir s'activer à côté du
        // nouveau ; relu juste avant, pour ne pas arrêter un contrat qui vient de l'être.
        const fresh = await stripe.subscriptions.retrieve(subscription.id);
        if (fresh.status === 'incomplete') await stripe.subscriptions.cancel(fresh.id);
        else if (LIVE.has(fresh.status)) return { refused: 'billing.pending' };
      }
    }
    if (holding) return { refused: 'billing.already' };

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
/** Le client Stripe d'un parent. C'est lui, et jamais celui d'un contrat, qui ouvre le
 *  portail : un contrat peut être posé par erreur sur le client d'une autre famille. */
export async function customerOf(service: Service, parentId: string): Promise<string | null> {
  const { data, error } = await service
    .from('stripe_customers')
    .select('stripe_customer_id')
    .eq('parent_id', parentId)
    .maybeSingle();
  if (error) throw error;
  return data?.stripe_customer_id ?? null;
}

async function ownContracts(stripe: Stripe, service: Service, parentId: string) {
  const [customer, known] = await Promise.all([
    customerOf(service, parentId),
    service.from('stripe_subscriptions').select('stripe_subscription_id').eq('parent_id', parentId),
  ]);
  if (known.error) throw known.error;
  return {
    customer,
    contracts: await contractsOf(
      stripe,
      parentId,
      customer,
      known.data.map((row) => row.stripe_subscription_id),
    ),
  };
}

/** Relire chez Stripe tous les contrats d'un parent, et rendre ceux qui courent encore. */
export async function refreshContracts(
  stripe: Stripe,
  service: Service,
  parentId: string,
): Promise<{ live: number; ending: number }> {
  const ticket = await takeTicket(service);
  const { contracts } = await ownContracts(stripe, service, parentId);
  for (const subscription of contracts)
    await apply(stripe, service, ticket, subscription, parentId);
  const live = contracts.filter(({ status }) => LIVE.has(status));
  return { live: live.length, ending: live.filter(isEnding).length };
}

const isEnding = (subscription: Stripe.Subscription) =>
  subscription.cancel_at !== null || subscription.cancel_at_period_end;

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
  const customer = await customerOf(service, parentId);
  if (customer) await closeOpenSessions(stripe, customer);

  for (const subscription of (await ownContracts(stripe, service, parentId)).contracts) {
    if (!stoppable(subscription.status)) continue;
    // Une période remboursée n'est plus une période payée.
    const paid =
      PAID.has(subscription.status) && !(await paymentsOf(stripe, subscription.id)).refunded;
    const ticket = await takeTicket(service);
    const after = !paid
      ? await stripe.subscriptions.cancel(subscription.id)
      : isEnding(subscription)
        ? await stripe.subscriptions.retrieve(subscription.id)
        : await stripe.subscriptions.update(subscription.id, { cancel_at_period_end: true });
    await apply(stripe, service, ticket, after, parentId);
    if (paid) outcome = 'scheduled';
    else if (outcome === 'none') outcome = 'stopped';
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
  await apply(stripe, service, ticket, after, parentId);
  return true;
}

// ------------------------------------------------------------- rapprochement
type Check = 'done' | 'missing' | 'failed' | 'silent';

/** Relire UN contrat connu de la base. Ne se lève jamais : un échec ne cache pas les autres. */
async function checkContract(stripe: Stripe, service: Service, id: string): Promise<Check> {
  try {
    await syncSubscription(stripe, service, id, null);
    return 'done';
  } catch (cause) {
    const { code, type } = (cause as { code?: string; type?: string } | null) ?? {};
    console.error('[paiement] contrat à relire', { id, code: code ?? type ?? 'unknown' });
    if (isMissing(cause)) {
      const { error } = await service.rpc('report_missing_subscription', { p_subscription_id: id });
      return error ? 'failed' : 'missing';
    }
    return type === 'StripeConnectionError' || type === 'StripeAPIError' ? 'silent' : 'failed';
  }
}

/**
 * RELIRE CE QU'UN ÉVÉNEMENT PERDU AURAIT LAISSÉ FAUX. La base dit quels contrats, et dans
 * quel ordre ; on continue jusqu'au dernier, ou jusqu'à la limite de temps. Le passage
 * suivant reprend où celui-ci s'est arrêté.
 */
export async function checkContracts(
  stripe: Stripe,
  service: Service,
  budget = 30_000,
): Promise<{ done: number; missing: number; failed: number }> {
  const count = { done: 0, missing: 0, failed: 0 };
  const deadline = Date.now() + budget;

  while (Date.now() < deadline) {
    const { data, error } = await service.rpc('claim_stripe_checks', { p_limit: 5 });
    if (error) throw error;
    if (data.length === 0) break;

    const results = await Promise.all(data.map((id) => checkContract(stripe, service, id)));
    for (const result of results) count[result === 'silent' ? 'failed' : result] += 1;
    // Stripe ne répond plus du tout : inutile d'user l'essai des autres.
    if (results.every((result) => result === 'silent')) break;
  }
  return count;
}

/**
 * Relire les contrats d'UNE famille quand elle ouvre un écran : elle ne dépend pas de la
 * tâche planifiée. Ni panne montrée, ni longue attente. `true` : quelque chose a été relu.
 */
export async function refreshFamilyQuietly(parentId: string): Promise<boolean> {
  try {
    const stripe = getStripe();
    if (!stripe) return false;
    const service = createServiceClient();
    const { data, error } = await service.rpc('claim_parent_checks', { p_parent_id: parentId });
    if (error) throw error;
    if (data.length === 0) return false;

    const reading = Promise.all(data.map((id) => checkContract(stripe, service, id)));
    const results = await Promise.race([
      reading,
      new Promise<Check[]>((resolve) => setTimeout(resolve, 5_000, [])),
    ]);
    return results.includes('done');
  } catch (cause) {
    console.error('[paiement] relecture impossible', {
      code: (cause as { code?: string } | null)?.code ?? 'unknown',
    });
    return false;
  }
}

/**
 * L'accès de cette famille est-il fermé ? La base tranche. Avant de montrer un mur, on relit
 * Stripe : un événement perdu ne doit pas fermer la porte à quelqu'un qui a payé.
 */
export async function accessIsClosed(client: SupabaseClient, parentId: string): Promise<boolean> {
  const closed = async () => {
    const { data } = await client.rpc('access_state');
    return (data as { has_access?: boolean } | null)?.has_access === false;
  };
  if (!(await closed())) return false;
  return (await refreshFamilyQuietly(parentId)) ? closed() : true;
}

// --------------------------------------------------- comptes effacés : rattrapage
/**
 * Arrête CE contrat, s'il court encore. PUIS relit ce qui a été payé : un prélèvement a pu
 * passer entre la suppression et l'arrêt, et c'est la base qui le reconnaît.
 */
async function stopContract(stripe: Stripe, service: Service, id: string): Promise<void> {
  const current = await contract(stripe, id);
  if (!current) return;
  if (stoppable(current.status)) {
    try {
      await stripe.subscriptions.cancel(id);
    } catch (cause) {
      // Déjà arrêté entre la lecture et l'ordre : c'est ce qu'on voulait.
      const now = await contract(stripe, id);
      if (now && stoppable(now.status)) throw cause;
    }
  }
  const ticket = await takeTicket(service);
  const after = await contract(stripe, id);
  if (after) await apply(stripe, service, ticket, after, null);
}

/**
 * Le client d'un compte effacé. Ses paiements ouverts se ferment, puis chaque contrat
 * trouvé passe par la base : elle seule dit s'il vient de ce compte, et inscrit alors sa
 * résiliation. Celui d'une famille d'ici lui reste.
 */
async function clearCustomer(stripe: Stripe, service: Service, customer: string): Promise<void> {
  await closeOpenSessions(stripe, customer);
  const ticket = await takeTicket(service);
  // Les contrats déjà terminés aussi : l'un d'eux a pu être payé trop tard.
  for (const subscription of await subscriptionsOf(stripe, customer)) {
    await apply(stripe, service, ticket, subscription, null);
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
  limit = 20,
): Promise<{ done: number; failed: number }> {
  let done = 0;
  let failed = 0;
  const finish = async (reference: string, reason?: string) => {
    const { error } = await service.rpc('finish_stripe_cancellation', {
      p_reference: reference,
      ...(reason ? { p_error: reason } : {}),
    });
    if (error) throw error;
  };

  // Vider un client peut inscrire des contrats : on reprend tant qu'il en vient. Une
  // demande prise est repoussée, donc la boucle finit.
  while (done + failed < limit) {
    const { data, error } = await service.rpc('claim_stripe_cancellations', {
      p_limit: limit - done - failed,
    });
    if (error) throw error;
    if (data.length === 0) break;

    for (const reference of data) {
      try {
        if (reference.startsWith('cus_')) await clearCustomer(stripe, service, reference);
        else await stopContract(stripe, service, reference);
        await finish(reference);
        done += 1;
      } catch (cause) {
        failed += 1;
        // Le code de l'erreur, jamais son message : il peut citer une adresse.
        const reason = (cause as { code?: string; type?: string } | null) ?? {};
        const code = reason.code ?? reason.type ?? 'unknown';
        console.error('[paiement] résiliation à reprendre', { reference, code });
        await finish(reference, code).catch(() => undefined);
      }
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
