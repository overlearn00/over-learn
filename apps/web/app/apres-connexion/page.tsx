import { redirect } from 'next/navigation';
import { requireParent } from '@/lib/session';
import { MFA_PATH } from '@/lib/staff';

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

  // L'ÉQUIPE D'ABORD, ET SON SECOND FACTEUR AVANT TOUT LE RESTE.
  //
  // Un membre de l'équipe a aussi un compte parent : le trigger
  // `handle_new_user` lui crée sa ligne dans `parents`. Sans ce détour, une
  // personne qui vient d'accepter une invitation d'équipe se voyait demander un
  // consentement parental, un code à quatre chiffres puis un profil enfant —
  // trois écrans qui n'ont rien à voir avec ce qu'elle venait faire, et aucune
  // trace du chemin vers l'administration.
  //
  // L'ordre n'est pas du confort : tant que le second facteur n'est pas
  // inscrit, `is_staff()` répond faux et la base refuse tout à cette session.
  if (state.staff_role && state.staff_needs_mfa) redirect(MFA_PATH);

  if (state.needs_consent) redirect('/bienvenue');
  if (state.needs_pin) redirect('/bienvenue/code');
  if (state.children_count === 0) redirect('/bienvenue/enfant');

  redirect('/qui-joue');
}
