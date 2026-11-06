import { redirect } from 'next/navigation';
import { requireParent } from '@/lib/session';

/**
 * Aiguillage après une connexion ou un lien de courriel.
 *
 * La décision n'est pas prise ici : elle est lue dans `account_state()`, qui
 * répond en base. Cette page ne fait que traduire cette réponse en URL — iOS
 * et Android liront la même fonction et suivront le même ordre.
 */
export const dynamic = 'force-dynamic';

export default async function AfterSignInPage() {
  const { state } = await requireParent();

  if (state.needs_consent) redirect('/bienvenue');
  if (state.needs_pin) redirect('/bienvenue/code');
  if (state.children_count === 0) redirect('/bienvenue/enfant');

  redirect('/qui-joue');
}
