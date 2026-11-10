'use server';

import { redirect } from 'next/navigation';
import { appUrl } from '@/lib/env';
import { getPlanByCode } from '@/lib/plans';
import { getStripe, findPriceId } from '@/lib/stripe';
import { requireUnlockedParent } from '@/lib/session';

/**
 * Ouvrir le paiement.
 *
 * La session de paiement est créée CÔTÉ SERVEUR : le navigateur ne voit jamais
 * la clé secrète, ni le tarif, ni le montant. Il reçoit une URL et s'y rend.
 *
 * Le tarif est celui de la FORMULE choisie : son `stripe_lookup_key` retrouve
 * le prix Stripe courant. Changer un prix se fait dans `/admin/formules`, sans
 * migration ni déploiement. La formule est relue en base sous la RLS : une
 * formule retirée de la vente n'est pas lisible par une famille, et un code
 * forgé dans le formulaire ne mène donc à aucun paiement.
 */
export async function startCheckoutAction(formData: FormData): Promise<void> {
  const back = '/espace-parent/abonnement';
  const stripe = getStripe();
  if (!stripe) redirect(`${back}?e=billing.unavailable`);

  const { client, userId, email } = await requireUnlockedParent(back);

  const plan = await getPlanByCode(client, String(formData.get('plan') ?? ''));
  const lookupKey = plan?.isActive ? (plan.stripeLookupKey ?? '') : '';
  const priceId = lookupKey ? await findPriceId(stripe, lookupKey) : null;

  if (!priceId) redirect(`${back}?e=billing.no.price`);

  const { data: existing } = await client
    .from('subscriptions')
    .select('stripe_customer_id')
    .eq('parent_id', userId)
    .maybeSingle();

  const session = await stripe.checkout.sessions.create({
    mode: 'subscription',
    line_items: [{ price: priceId, quantity: 1 }],
    success_url: `${appUrl()}${back}?ok=billing.thanks`,
    cancel_url: `${appUrl()}${back}?e=billing.canceled`,
    // Le lien entre le paiement et le compte : c'est par là que le webhook
    // retrouvera le parent. Sans cela, un paiement arriverait sans propriétaire.
    client_reference_id: userId,
    metadata: { parent_id: userId },
    subscription_data: {
      metadata: { parent_id: userId, plan_code: plan?.code ?? '' },
      // L'essai Stripe de la formule, s'il y en a un. L'essai gratuit du
      // produit, lui, est déjà compté par `access_state`.
      ...(plan && plan.trialDays > 0 ? { trial_period_days: plan.trialDays } : {}),
    },
    ...(existing?.stripe_customer_id
      ? { customer: existing.stripe_customer_id }
      : email
        ? { customer_email: email }
        : {}),
  });

  if (!session.url) redirect(`${back}?e=billing.unavailable`);

  redirect(session.url);
}
