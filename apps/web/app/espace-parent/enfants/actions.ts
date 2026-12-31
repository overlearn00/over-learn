'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, rpcErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import { readPreferences } from '@/lib/reading';
import { writeThemeCookie } from '@/lib/theme-cookie';
import {
  clearActiveChildId,
  getActiveChildId,
  engageChildLock,
  lockParentArea,
  requireChildSwitchAllowed,
  requireUnlockedParent,
  setActiveChildId,
} from '@/lib/session';

/**
 * Profils enfants : créer, modifier, supprimer, choisir qui joue.
 *
 * Ce que ce fichier NE fait pas : vérifier le consentement, compter les
 * profils, ou s'assurer que le parent est bien le propriétaire. Ces trois
 * règles sont dans la base (triggers OL003/OL006, OL002, et la RLS). Ici on
 * se contente d'écrire et de traduire l'erreur éventuelle — c'est la seule
 * façon pour que le web, iOS et Android obéissent aux mêmes règles.
 *
 * Ce qu'il fait : demander que l'espace parent soit ouvert. L'enfant joue dans
 * la session de son parent, donc la base ne peut pas les distinguer ; et une
 * action s'appelle sans passer par la page qui la garde.
 */

function name(formData: FormData): string {
  return String(formData.get('first_name') ?? '').trim();
}

/*
  Format du code, vérifié avant l'appel : un champ vide ou à trois chiffres ne
  peut pas être le bon code, et l'envoyer ferait compter un essai pour rien —
  cinq hésitations verrouilleraient le compte un quart d'heure. La règle, elle,
  reste en base (`set_parent_pin`, `verify_parent_pin`).
*/
const PIN_PATTERN = /^[0-9]{4,6}$/;

export async function createChildAction(formData: FormData): Promise<void> {
  const firstName = name(formData);
  const levelCode = String(formData.get('level_code') ?? '');
  const next = internalPath(formData.get('next'), '/espace-parent/enfants');
  const back = internalPath(formData.get('back'), '/espace-parent/enfants/nouveau');

  if (firstName.length === 0) redirect(`${back}?e=common.required`);

  const { client, userId } = await requireUnlockedParent(back);
  const { data, error } = await client
    .from('children')
    .insert({ parent_id: userId, first_name: firstName, level_code: levelCode })
    .select('id')
    .single();

  if (error) redirect(`${back}?e=${dbErrorKey(error)}`);

  // Premier profil : il devient l'enfant actif, sinon la page « qui joue ? »
  // s'ouvrirait sur un seul nom à cliquer pour rien.
  if (data && !(await getActiveChildId(userId))) {
    await setActiveChildId(userId, data.id);
  }

  redirect(`${next}?ok=children.saved`);
}

export async function updateChildAction(formData: FormData): Promise<void> {
  const childId = String(formData.get('child_id') ?? '');
  const firstName = name(formData);
  const levelCode = String(formData.get('level_code') ?? '');

  if (firstName.length === 0) {
    redirect(`/espace-parent/enfants/${childId}?e=common.required`);
  }

  const { client } = await requireUnlockedParent(`/espace-parent/enfants/${childId}`);
  // Pas de clause sur parent_id : la RLS s'en charge, et l'ajouter laisserait
  // croire que c'est elle qui protège.
  const { error } = await client
    .from('children')
    .update({ first_name: firstName, level_code: levelCode })
    .eq('id', childId);

  if (error) redirect(`/espace-parent/enfants/${childId}?e=${dbErrorKey(error)}`);

  redirect('/espace-parent/enfants?ok=children.saved');
}

/**
 * SUPPRIMER UN PROFIL : UNE FONCTION, ET LE CODE PARENTAL.
 *
 * L'action faisait `children.delete` à travers la RLS. Deux changements, et le
 * second est la raison du premier (ADR 0055) :
 *
 *  - la suppression passe par `delete_child`, qui vérifie la filiation
 *    elle-même et demande le CODE PARENTAL. Le comptage des échecs et le
 *    verrou de quinze minutes sont ceux de `verify_parent_pin` : une seule
 *    garde pour le web, iOS et Android ;
 *  - le privilège DELETE a été retiré à `authenticated` sur `children`. Sans
 *    cela, la garde n'aurait existé que dans l'écran qui veut bien la
 *    demander.
 *
 * Elle rend un STATUT et ne lève pas sur un code faux : une exception
 * annulerait la transaction, donc l'échec qu'elle vient d'enregistrer. Même
 * lecture qu'à la porte du code, et les mêmes messages.
 */
export async function deleteChildAction(formData: FormData): Promise<void> {
  const childId = String(formData.get('child_id') ?? '');
  const pin = String(formData.get('pin') ?? '');
  const back = `/espace-parent/enfants/${childId}`;

  if (!PIN_PATTERN.test(pin)) redirect(`${back}?e=onboarding.pin.format`);

  const { client, userId } = await requireUnlockedParent(back);
  const { data, error } = await client.rpc('delete_child', {
    p_child_id: childId,
    p_pin: pin,
  });

  // OL001 arrive ici : le verrou du code était déjà actif avant cet essai.
  if (error) redirect(`${back}?e=${rpcErrorKey(error)}`);
  // Et voici l'essai qui vient de le poser : même message, une tentative plus tôt.
  if (data === 'locked') redirect(`${back}?e=error.OL001`);
  if (data !== 'ok') redirect(`${back}?e=pin.gate.wrong`);

  // L'enfant supprimé était peut-être celui qui jouait : le cookie doit suivre,
  // sinon le mode enfant désignerait un profil qui n'existe plus. L'état de
  // l'appareil reste côté client (ADR 0012, ADR 0050).
  if ((await getActiveChildId(userId)) === childId) {
    await clearActiveChildId();
  }

  redirect('/espace-parent/enfants?ok=children.deleted');
}

/** « Qui joue ? » : choix du profil actif, puis entrée en mode enfant. */
export async function selectChildAction(formData: FormData): Promise<void> {
  const childId = String(formData.get('child_id') ?? '');

  // La page refuse déjà de s'afficher ; un formulaire resté ouvert dans un
  // onglet, lui, s'envoie encore. Le refus est donc aussi ici.
  const { client, userId } = await requireChildSwitchAllowed();

  /*
    LE PROFIL DOIT APPARTENIR À CE COMPTE, ET C'EST LA BASE QUI LE DIT.

    Un premier commentaire affirmait que « la RLS le garantit déjà à la
    lecture ». C'était faux pour un compte d'équipe : `children_select_staff`
    laisse `admin` et `support` lire TOUS les enfants, et ce contrôle laissait
    donc passer n'importe quel identifiant — un formulaire forgé installait le
    mode enfant sur le profil d'un inconnu (audit de la PR 18, point 3).

    Le correctif avait été d'écrire le filtre `parent_id` ici. Il est désormais
    DANS `child_for_device`, qui rend `null` pour un profil d'une autre famille
    (ADR 0055) : une barrière au lieu d'une recopie par client.
  */
  const { data } = await client.rpc('child_for_device', { p_child_id: childId });
  if (!data) redirect('/qui-joue?e=error.forbidden');
  const profile = data as unknown as { reading_preferences: unknown };

  await setActiveChildId(userId, childId);

  /*
    ET LE THÈME DE CET ENFANT DEVIENT CELUI DE L'ÉCRAN.

    Le rendu lit un cookie, parce que `<html>` est posé avant qu'on sache quel
    enfant joue. Le choix, lui, est mémorisé avec les préférences de lecture de
    l'enfant. C'est ici — au moment où l'on sait enfin qui joue — que l'un
    rejoint l'autre : sinon un enfant qui préfère le sombre retrouverait le
    réglage de son frère sur la tablette partagée.
  */
  await writeThemeCookie(readPreferences(profile.reading_preferences).theme);

  // Entrer en mode enfant REFERME l'espace parent. Sans cela, la fenêtre de
  // trente minutes ouverte par la connexion survivait au passage en mode
  // enfant : l'enfant revenait à « qui joue ? », cliquait « espace parent »,
  // et entrait sans code. Le verrou est posé ici ET constaté par la page
  // /enfant, pour couvrir aussi une entrée directe par l'URL.
  await lockParentArea();
  // Et le marqueur qui garde l'administration : la menace qu'il ferme est
  // exactement celle-ci, un enfant qui a la main sur le navigateur.
  await engageChildLock(userId);

  redirect('/enfant');
}
