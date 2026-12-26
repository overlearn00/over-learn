import 'server-only';
import type Stripe from 'stripe';
import type { SupabaseClient } from '@over-learn/db';
import { writeErrorKey } from '@/lib/errors';
import { getPlanByCode } from '@/lib/plans';
import { getStripe, syncPlanPrice } from '@/lib/stripe';

/**
 * ALIGNER STRIPE SUR UNE FORMULE ENREGISTRÉE : la règle, écrite une fois pour la
 * page du site et pour les applications (ADR 0093).
 *
 * L'appelant donne un CODE, jamais un montant : la formule est relue en base, et
 * c'est ce qui y est écrit qui part chez Stripe. Il a déjà vérifié qu'il parle à
 * un administrateur.
 */

/** La forme du code d'une formule : celle que la base exige. */
export const PLAN_CODE = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

/**
 * La clé du message à afficher : prix créé, prix inchangé, Stripe non configuré
 * (ou formule sans montant ni clé), ou refus de Stripe.
 */
export type PlanSyncKey =
  | 'admin.plans.stripe.synced'
  | 'admin.plans.stripe.unchanged'
  | 'admin.plans.stripe.skipped'
  | 'admin.plans.stripe.failed';

export async function alignPlanWithStripe(
  client: SupabaseClient,
  code: string,
  stripeClient: () => Stripe | null = getStripe,
): Promise<PlanSyncKey> {
  const stripe = stripeClient();
  if (!stripe) return 'admin.plans.stripe.skipped';

  const plan = await getPlanByCode(client, code);
  if (!plan || plan.amountCents === null || !plan.stripeLookupKey) {
    return 'admin.plans.stripe.skipped';
  }

  try {
    const { priceId, created } = await syncPlanPrice(stripe, {
      code: plan.code,
      name: plan.name.fr ?? plan.code,
      amountCents: plan.amountCents,
      currency: plan.currency,
      interval: plan.interval,
      lookupKey: plan.stripeLookupKey,
      knownPriceId: plan.stripePriceId,
    });

    if (priceId !== plan.stripePriceId) {
      const refusal = writeErrorKey(
        await client
          .from('plans')
          .update({ stripe_price_id: priceId })
          .eq('code', code)
          .select('code'),
      );
      // Le prix existe chez Stripe mais la formule ne le connaît pas : son
      // paiement serait refusé, et l'écran ne doit pas la dire synchronisée.
      if (refusal) return 'admin.plans.stripe.failed';
    }

    return created ? 'admin.plans.stripe.synced' : 'admin.plans.stripe.unchanged';
  } catch {
    return 'admin.plans.stripe.failed';
  }
}
