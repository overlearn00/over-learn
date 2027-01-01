'use server';

import { redirect } from 'next/navigation';
import { createServiceClient } from '@over-learn/db';
import { appUrl } from '@/lib/env';
import { priceMatchesPlan } from '@/lib/plan-price';
import { getPlanByCode } from '@/lib/plans';
import { requireUnlockedParent } from '@/lib/session';
import { findActivePrice, getStripe } from '@/lib/stripe';
import {
  cancelContract,
  customerOf,
  openCheckout,
  refreshContracts,
  resumeContract,
} from '@/lib/subscription';

/**
 * LES GESTES DE L'ABONNEMENT, derrière le code parental.
 *
 * Chacun parle à Stripe côté serveur : le navigateur ne voit ni la clé secrète, ni le
 * tarif. Et chacun peut tomber sur un Stripe qui ne répond pas : le parent lit alors une
 * phrase, et sait que rien n'a été prélevé.
 *
 * `redirect` lève une exception pour quitter l'action : il reste donc hors des `try`.
 */
const PAGE = '/espace-parent/abonnement';
const DOWN = `${PAGE}?e=billing.provider.down`;
const UNCONFIRMED = `${PAGE}?e=billing.unconfirmed`;

/** Exécute le geste, et rend l'adresse où aller ensuite. */
async function attempt(
  name: string,
  work: () => Promise<string>,
  failed: () => Promise<string> = async () => DOWN,
): Promise<string> {
  try {
    return await work();
  } catch (cause) {
    const reason = (cause as { code?: string; type?: string } | null) ?? {};
    console.error(`[paiement] ${name}`, { code: reason.code ?? reason.type ?? 'unknown' });
    return failed();
  }
}

/**
 * APRÈS UN ORDRE DONT ON N'A PAS LA RÉPONSE. Stripe a pu l'exécuter avant la panne : on
 * ne dit donc pas que rien n'a changé. On relit, et Stripe tranche ; sinon, on dit qu'on
 * ne sait pas.
 */
async function reread(
  userId: string,
  say: (contracts: { live: number; ending: number }) => string,
): Promise<string> {
  const stripe = getStripe();
  if (!stripe) return UNCONFIRMED;
  return attempt(
    'relecture impossible',
    async () => say(await refreshContracts(stripe, createServiceClient(), userId)),
    async () => UNCONFIRMED,
  );
}

/**
 * Ouvrir le paiement de LA formule choisie.
 *
 * La formule est relue en base sous la RLS : une formule retirée de la vente n'est pas
 * lisible par une famille, et un code forgé dans le formulaire ne mène à aucun paiement.
 */
export async function startCheckoutAction(formData: FormData): Promise<void> {
  const stripe = getStripe();
  if (!stripe) redirect(`${PAGE}?e=billing.unavailable`);

  const { client, userId, email } = await requireUnlockedParent(PAGE);

  const target = await attempt('ouverture impossible', async () => {
    const plan = await getPlanByCode(client, String(formData.get('plan') ?? ''));
    const lookupKey = plan?.isActive ? (plan.stripeLookupKey ?? '') : '';
    const price = lookupKey ? await findActivePrice(stripe, lookupKey) : null;
    if (!plan || !price) return `${PAGE}?e=billing.no.price`;

    /*
      LE PRIX FACTURÉ DOIT ÊTRE CELUI QU'ON A AFFICHÉ (audit de la PR 21).

      L'écran a montré `plans.amount_cents` ; Stripe prélèverait le prix trouvé
      par la clé. S'ils divergent — synchronisation ratée, Stripe absent au
      moment d'enregistrer, prix modifié à la main dans Stripe —, on REFUSE de
      partir au paiement plutôt que de faire payer à une famille un montant
      qu'elle n'a pas lu. Le journal du serveur garde la trace, sans aucune donnée
      personnelle : le code de la formule et les deux montants suffisent à
      l'administration pour resynchroniser.
    */
    if (!priceMatchesPlan(price, plan)) {
      console.error('[paiement] prix Stripe différent de la formule, paiement refusé', {
        plan: plan.code,
        price: price.id,
        stripe: {
          amount: price.unit_amount,
          currency: price.currency,
          interval: price.recurring?.interval,
        },
        formule: { amount: plan.amountCents, currency: plan.currency, interval: plan.interval },
      });
      return `${PAGE}?e=billing.no.price`;
    }

    const answer = await openCheckout(stripe, createServiceClient(), {
      parentId: userId,
      email,
      priceId: price.id,
      planCode: plan.code,
      // Stripe remplace lui-même {CHECKOUT_SESSION_ID}.
      successUrl: `${appUrl()}${PAGE}/retour?session_id={CHECKOUT_SESSION_ID}`,
      cancelUrl: `${appUrl()}${PAGE}?e=billing.canceled`,
    });
    if ('url' in answer) return answer.url;
    return answer.refused === 'billing.pending'
      ? `${PAGE}?attente=1`
      : `${PAGE}?e=${answer.refused}`;
  });

  redirect(target);
}

/** La carte et les factures : le portail de Stripe, ouvert pour ce client seulement. */
export async function openPortalAction(): Promise<void> {
  const stripe = getStripe();
  if (!stripe) redirect(`${PAGE}?e=billing.unavailable`);
  const { userId } = await requireUnlockedParent(PAGE);

  let target = `${PAGE}?e=billing.portal.unavailable`;
  try {
    const customer = await customerOf(createServiceClient(), userId);
    if (customer) {
      const session = await stripe.billingPortal.sessions.create({
        customer,
        return_url: `${appUrl()}${PAGE}`,
      });
      target = session.url;
    }
  } catch (cause) {
    // Portail non configuré, ou Stripe absent : la résiliation reste possible ici.
    console.error('[paiement] portail indisponible', {
      code: (cause as { code?: string } | null)?.code ?? 'unknown',
    });
  }
  redirect(target);
}

/**
 * RÉSILIER, sans passer par le portail : il se configure chez Stripe, et un portail mal
 * réglé laisserait un parent sans sortie. Ce bouton ne dépend d'aucun réglage.
 */
export async function cancelContractAction(): Promise<void> {
  const stripe = getStripe();
  if (!stripe) redirect(`${PAGE}?e=billing.unavailable`);
  const { userId } = await requireUnlockedParent(PAGE);

  redirect(
    await attempt(
      'résiliation impossible',
      async () => {
        const outcome = await cancelContract(stripe, createServiceClient(), userId);
        if (outcome === 'none') return `${PAGE}?e=billing.cancel.none`;
        return `${PAGE}?ok=${outcome === 'scheduled' ? 'billing.cancel.done' : 'billing.cancel.done.now'}`;
      },
      () =>
        reread(userId, ({ live, ending }) => {
          if (live === 0) return `${PAGE}?ok=billing.cancel.done.now`;
          // Stripe répond de nouveau, et le contrat court toujours : rien n'a changé.
          return live === ending ? `${PAGE}?ok=billing.cancel.done` : DOWN;
        }),
    ),
  );
}

/** « Vérifier » : relire l'état chez Stripe, quand un ordre est resté sans réponse. */
export async function checkContractAction(): Promise<void> {
  if (!getStripe()) redirect(`${PAGE}?e=billing.unavailable`);
  const { userId } = await requireUnlockedParent(PAGE);
  const target = await attempt(
    'vérification impossible',
    async () => {
      // La base tient la limite : une vérification par minute.
      const { data, error } = await createServiceClient().rpc('claim_billing_check', {
        p_parent_id: userId,
      });
      if (error) throw error;
      return data ? reread(userId, () => PAGE) : `${PAGE}?e=billing.check.wait`;
    },
    async () => UNCONFIRMED,
  );
  redirect(target);
}

export async function resumeContractAction(): Promise<void> {
  const stripe = getStripe();
  if (!stripe) redirect(`${PAGE}?e=billing.unavailable`);
  const { client, userId } = await requireUnlockedParent(PAGE);

  redirect(
    await attempt(
      'reprise impossible',
      async () => {
        const { data } = await client
          .from('subscriptions')
          .select('stripe_subscription_id')
          .eq('parent_id', userId)
          .maybeSingle();
        if (!data?.stripe_subscription_id) return `${PAGE}?e=billing.cancel.none`;
        const resumed = await resumeContract(
          stripe,
          createServiceClient(),
          data.stripe_subscription_id,
          userId,
        );
        return resumed ? `${PAGE}?ok=billing.resume.done` : `${PAGE}?e=billing.cancel.none`;
      },
      () =>
        reread(userId, ({ live, ending }) =>
          live > ending ? `${PAGE}?ok=billing.resume.done` : DOWN,
        ),
    ),
  );
}
