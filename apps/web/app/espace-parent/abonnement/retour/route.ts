import { redirect } from 'next/navigation';
import { createServiceClient } from '@over-learn/db';
import { getOptionalUser } from '@/lib/session';
import { getStripe } from '@/lib/stripe';
import { syncSubscription } from '@/lib/subscription';

/**
 * RETOUR DE PAIEMENT.
 *
 * Le parent revient souvent avant le webhook. On relit donc la session chez Stripe et on
 * écrit l'abonnement tout de suite, par le même chemin que le webhook. Si ce n'est pas
 * encore tranché, l'écran dit que la confirmation est en cours, et ne propose pas de
 * payer une seconde fois.
 *
 * L'adresse porte un identifiant de session : il ne vaut que pour le compte connecté qui
 * l'a ouverte. L'espace parent, lui, garde son code.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/espace-parent/abonnement';
const SESSION_ID = /^cs_[A-Za-z0-9_]{1,250}$/u;

async function outcome(sessionId: string, userId: string): Promise<string> {
  const pending = `${PAGE}?attente=1`;
  try {
    const stripe = getStripe();
    if (!stripe) return PAGE;
    const session = await stripe.checkout.sessions.retrieve(sessionId);
    if (session.client_reference_id !== userId || session.status !== 'complete') return PAGE;

    const id =
      typeof session.subscription === 'string' ? session.subscription : session.subscription?.id;
    if (!id) return pending;

    const { subscription } = await syncSubscription(stripe, createServiceClient(), id, userId);
    return subscription.status === 'active' || subscription.status === 'trialing'
      ? `${PAGE}?ok=billing.thanks`
      : pending;
  } catch {
    // Le paiement est peut-être passé : on ne dit surtout pas le contraire.
    return pending;
  }
}

export async function GET(request: Request): Promise<never> {
  const sessionId = new URL(request.url).searchParams.get('session_id') ?? '';
  const { userId } = await getOptionalUser();
  if (!userId) redirect(`/connexion?next=${encodeURIComponent(PAGE)}`);
  redirect(SESSION_ID.test(sessionId) ? await outcome(sessionId, userId) : PAGE);
}
