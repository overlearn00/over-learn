'use server';

import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { createServerTranslator, resolveLocale } from '@over-learn/i18n';
import { dbErrorKey, rpcErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import {
  clearActiveChildId,
  lockParentArea,
  requireParentWithPin,
  requireUnlockedParent,
} from '@/lib/session';
import { settleCancellationsQuietly } from '@/lib/subscription';
import { cookieOptions, LOCALE_COOKIE } from '@/lib/signed-cookie';

const SETTINGS = '/espace-parent/reglages';
const ONE_YEAR = 365 * 24 * 60 * 60;

/*
  Format du code, vérifié ici AVANT l'appel. C'est de la saisie, pas une règle
  (la règle est dans `set_parent_pin`), et elle a un intérêt précis : un champ
  vide ou à trois chiffres ne peut pas être le bon code, et l'envoyer ferait
  compter un essai pour rien — cinq hésitations verrouilleraient le compte un
  quart d'heure. Tout parent qui atteint cet écran a un code : `requireParentWithPin`
  renvoie à `/bienvenue/code` sinon.
*/
const PIN_PATTERN = /^[0-9]{4,6}$/;

/** Nom affiché et langue : les deux seules colonnes qu'un parent peut écrire. */
export async function updateProfileAction(formData: FormData): Promise<void> {
  const displayName = String(formData.get('display_name') ?? '').trim();
  const locale = resolveLocale(formData.get('locale'));

  const { client, userId } = await requireUnlockedParent(SETTINGS);
  const { error } = await client
    .from('parents')
    .update({ display_name: displayName.length > 0 ? displayName : null, locale })
    .eq('id', userId);

  if (error) redirect(`${SETTINGS}?e=${dbErrorKey(error)}`);

  const store = await cookies();
  store.set(LOCALE_COOKIE, locale, { ...cookieOptions(ONE_YEAR), httpOnly: false });

  redirect(`${SETTINGS}?ok=settings.saved`);
}

/**
 * SUPPRESSION DU COMPTE. Quatre verrous, et un seul est côté écran :
 *  1. une case à cocher qui dit que c'est définitif (saisie, ici) ;
 *  2. le mot à recopier, désormais comparé PAR LA BASE (OL068) ;
 *  3. le code parental, vérifié par `verify_parent_pin` DANS `delete_account` ;
 *  4. une connexion de moins de cinq minutes, exigée par la base (OL004).
 *
 * La comparaison du mot reste ici EN PLUS, pour afficher le refus sans
 * aller-retour. C'est du confort : le refus qui compte est celui de la base,
 * sans quoi iOS devrait refaire la comparaison — à la casse près, et la recette
 * du 11 novembre 2026 a montré ce que coûte de la rater (ADR 0055).
 *
 * LE MOT ATTENDU EST CELUI DE LA LANGUE DU COMPTE, pas de la langue
 * d'affichage : la base le lit dans `parents.locale`, et le cookie de langue
 * peut dire autre chose. On construit donc un second traducteur sur la langue
 * du compte pour le comparer — et l'écran, lui, nomme ce mot dans un trou.
 */
export async function deleteAccountAction(formData: FormData): Promise<void> {
  const understood = formData.get('understood') === '1';
  const typed = String(formData.get('keyword') ?? '').trim();
  const pin = String(formData.get('pin') ?? '');

  const { client, userId, state } = await requireUnlockedParent(SETTINGS);

  // Les trois contrôles de saisie dans l'ordre du formulaire, pour que le
  // message désigne le champ que le parent vient de remplir.
  if (!understood) redirect(`${SETTINGS}?e=settings.delete.step1`);

  const accountT = await createServerTranslator(client, resolveLocale(state.locale));
  if (typed !== accountT('settings.delete.keyword')) {
    redirect(`${SETTINGS}?e=settings.delete.keywordMismatch`);
  }

  if (!PIN_PATTERN.test(pin)) redirect(`${SETTINGS}?e=onboarding.pin.format`);

  const { data, error } = await client.rpc('delete_account', {
    p_parent_id: userId,
    p_confirmation: typed,
    p_pin: pin,
  });

  // OL004 (connexion trop ancienne), OL068 (mot refusé par la base) et OL001
  // (verrou du code déjà actif) arrivent ici.
  if (error) redirect(`${SETTINGS}?e=${rpcErrorKey(error)}`);
  // Le code faux rend un statut : une exception annulerait la transaction,
  // donc le comptage des échecs qu'elle vient d'écrire.
  if (data === 'locked') redirect(`${SETTINGS}?e=error.OL001`);
  if (data !== 'ok') redirect(`${SETTINGS}?e=pin.gate.wrong`);

  // L'abonnement s'arrête maintenant. La base a noté la demande en effaçant le compte :
  // si Stripe ne répond pas, elle sera reprise, et le parent n'a rien à refaire.
  await settleCancellationsQuietly();

  // Le compte n'existe plus : la session qui le désigne non plus.
  await client.auth.signOut();
  await lockParentArea();
  await clearActiveChildId();

  redirect('/connexion?ok=settings.delete.done');
}

/**
 * Reconnexion volontaire avant une action sensible : on ferme la session, le
 * parent ressaisit son mot de passe, et la base voit alors une connexion
 * fraîche. Plus simple et plus honnête qu'un formulaire qui redemanderait le
 * mot de passe pour le comparer nous-mêmes.
 */
export async function signOutForFreshLoginAction(formData: FormData): Promise<void> {
  const next = internalPath(formData.get('next'), SETTINGS);

  const { client } = await requireParentWithPin();
  await client.auth.signOut();
  await lockParentArea();
  await clearActiveChildId();

  redirect(`/connexion?e=error.OL004&next=${encodeURIComponent(next)}`);
}
