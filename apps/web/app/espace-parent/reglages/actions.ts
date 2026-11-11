'use server';

import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { resolveLocale } from '@over-learn/i18n';
import { dbErrorKey, rpcErrorKey } from '@/lib/errors';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import {
  clearActiveChildId,
  lockParentArea,
  requireOnboardedParent,
  requireUnlockedParent,
} from '@/lib/session';
import { cookieOptions, LOCALE_COOKIE } from '@/lib/signed-cookie';

const SETTINGS = '/espace-parent/reglages';
const ONE_YEAR = 365 * 24 * 60 * 60;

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
 * SUPPRESSION DU COMPTE. Trois verrous, dans cet ordre :
 *  1. une case à cocher qui dit que c'est définitif ;
 *  2. un mot à recopier (le mot vient de `ui_strings`, donc traduit) ;
 *  3. une connexion de moins de cinq minutes, exigée par la base (OL004).
 *
 * Le troisième est le seul qui compte vraiment : les deux premiers protègent de
 * l'erreur, le dernier protège d'un enfant ou d'une session volée. C'est pour
 * cela qu'il est en base et non ici.
 */
export async function deleteAccountAction(formData: FormData): Promise<void> {
  const understood = formData.get('understood') === '1';
  const typed = String(formData.get('keyword') ?? '').trim();

  const { client, userId, state } = await requireUnlockedParent(SETTINGS);
  const { t } = await getPage(client, state.locale);

  if (!understood) redirect(`${SETTINGS}?e=settings.delete.step1`);

  /*
    Le mot attendu est un texte de la base : en anglais, ce n'est pas le même.

    COMPARAISON EXACTE, casse comprise. Elle l'était à la casse près, et la
    recette manuelle du 11 novembre l'a payé : « supprimer » tapé en minuscules
    pour éprouver le refus a supprimé le compte. Tout l'intérêt d'un mot à
    recopier est d'exiger un geste délibéré ; accepter autre chose que ce que
    l'écran affiche vide la garde de son sens.
  */
  const expected = t('settings.delete.keyword');
  if (typed !== expected) {
    redirect(`${SETTINGS}?e=settings.delete.keywordMismatch`);
  }

  const { error } = await client.rpc('delete_account', { p_parent_id: userId });
  if (error) redirect(`${SETTINGS}?e=${rpcErrorKey(error)}`);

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

  const { client } = await requireOnboardedParent();
  await client.auth.signOut();
  await lockParentArea();
  await clearActiveChildId();

  redirect(`/connexion?e=error.OL004&next=${encodeURIComponent(next)}`);
}
