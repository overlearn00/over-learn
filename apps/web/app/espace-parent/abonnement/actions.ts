'use server';

import { redirect } from 'next/navigation';
import { appUrl } from '@/lib/env';
import { getStripe, findPriceId } from '@/lib/stripe';
import { requireUnlockedParent } from '@/lib/session';

/**
 * Ouvrir le paiement.
 *
 * La session de paiement est créée CÔTÉ SERVEUR : le navigateur ne voit jamais
 * la clé secrète, ni le tarif, ni le montant. Il reçoit une URL et s'y rend.
 *
 * Le tarif est retrouvé par `lookup_key`, lui-même lu dans `app_settings` :
 * changer de prix ne demande ni migration ni déploiement.
 */
export async function startCheckoutAction(): Promise<void> {
  const back = '/espace-parent/abonnement';
  const stripe = getStripe();
  if (!stripe) redirect(`${back}?e=billing.unavailable`);

  const { client, userId, email } = await requireUnlockedParent(back);

  const { data: setting } = await client
    .from('app_settings')
    .select('value')
    .eq('key', 'subscription_price_lookup_key')
    .maybeSingle();

  const lookupKey = setting ? String(setting.value).replaceAll('"', '') : '';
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
    subscription_data: { metadata: { parent_id: userId } },
    ...(existing?.stripe_customer_id
      ? { customer: existing.stripe_customer_id }
      : email
        ? { customer_email: email }
        : {}),
  });

  if (!session.url) redirect(`${back}?e=billing.unavailable`);

  redirect(session.url);
}
