/**
 * LE PRIX FACTURÉ EST-IL CELUI QU'ON AFFICHE ?
 *
 * Le site et l'écran d'abonnement affichent `plans.amount_cents` ; le paiement
 * prélève le prix Stripe retrouvé par `stripe_lookup_key`. Les deux devraient
 * coïncider, et la synchronisation de l'administration y veille — mais ils
 * divergent dès qu'une synchronisation a échoué, que Stripe n'était pas
 * configuré au moment d'enregistrer, ou que quelqu'un a modifié un prix
 * directement dans le tableau de bord de Stripe. Une famille paierait alors un
 * montant différent de celui qu'elle a lu (audit de la PR 21, point 1).
 *
 * Cette fonction tranche, et elle est PURE : aucun appel réseau, donc elle se
 * teste sans Stripe (`e2e/00-prix-formule.spec.ts`). Le paiement refuse de
 * partir quand elle répond non, et l'administration affiche « non
 * synchronisée ».
 *
 * Ce qui doit coïncider : le montant, la devise et la période — période
 * entendue au sens complet, l'unité ET son multiple. Un prix Stripe de
 * 9,90 € « tous les 3 mois » (`interval: 'month'`, `interval_count: 3`) dit la
 * même unité qu'une formule mensuelle sans être elle : la famille paierait le
 * bon montant trois fois moins souvent. Les formules d'Over'Learn n'ont que
 * deux périodes, mensuelle et annuelle, donc le multiple attendu est toujours
 * 1 ; tout autre multiple refuse le paiement. Le produit, le nom ou les
 * métadonnées n'engagent pas la famille ; le montant prélevé et sa fréquence,
 * si.
 */

/** Ce qu'on lit d'un prix Stripe : la forme minimale, sans dépendre du paquet. */
export interface StripePriceLike {
  unit_amount: number | null;
  currency: string;
  recurring: { interval: string; interval_count: number } | null;
}

export interface PlanPriceLike {
  amountCents: number | null;
  currency: string;
  interval: 'month' | 'year';
}

export function priceMatchesPlan(price: StripePriceLike, plan: PlanPriceLike): boolean {
  if (plan.amountCents === null || price.unit_amount === null) return false;
  return (
    price.unit_amount === plan.amountCents &&
    price.currency.toLowerCase() === plan.currency.toLowerCase() &&
    price.recurring?.interval === plan.interval &&
    price.recurring.interval_count === 1
  );
}

/**
 * L'état d'une formule vis-à-vis de Stripe, pour l'administration.
 *
 * Synchronisée seulement si les TROIS tiennent : un prix actif existe pour la
 * clé, c'est bien celui que la formule a enregistré, et il dit la même chose
 * qu'elle. Un `stripe_price_id` vide, un prix remplacé dans Stripe, ou un
 * montant modifié pendant que Stripe était absent rendent « non
 * synchronisée ».
 */
export function planSyncState(
  activePrice: (StripePriceLike & { id: string }) | null,
  plan: PlanPriceLike & { stripePriceId: string | null },
): 'synced' | 'unsynced' {
  if (!activePrice || !plan.stripePriceId) return 'unsynced';
  if (activePrice.id !== plan.stripePriceId) return 'unsynced';
  return priceMatchesPlan(activePrice, plan) ? 'synced' : 'unsynced';
}
