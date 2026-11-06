'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import {
  clearActiveChildId,
  getActiveChildId,
  lockParentArea,
  requireOnboardedParent,
  requireParent,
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
 */

function name(formData: FormData): string {
  return String(formData.get('first_name') ?? '').trim();
}

export async function createChildAction(formData: FormData): Promise<void> {
  const firstName = name(formData);
  const levelCode = String(formData.get('level_code') ?? '');
  const next = internalPath(formData.get('next'), '/espace-parent/enfants');
  const back = internalPath(formData.get('back'), '/espace-parent/enfants/nouveau');

  if (firstName.length === 0) redirect(`${back}?e=common.required`);

  const { client, userId } = await requireParent();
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

  const { client } = await requireOnboardedParent();
  // Pas de clause sur parent_id : la RLS s'en charge, et l'ajouter laisserait
  // croire que c'est elle qui protège.
  const { error } = await client
    .from('children')
    .update({ first_name: firstName, level_code: levelCode })
    .eq('id', childId);

  if (error) redirect(`/espace-parent/enfants/${childId}?e=${dbErrorKey(error)}`);

  redirect('/espace-parent/enfants?ok=children.saved');
}

export async function deleteChildAction(formData: FormData): Promise<void> {
  const childId = String(formData.get('child_id') ?? '');

  const { client, userId } = await requireOnboardedParent();
  const { error } = await client.from('children').delete().eq('id', childId);

  if (error) redirect(`/espace-parent/enfants/${childId}?e=${dbErrorKey(error)}`);

  // L'enfant supprimé était peut-être celui qui jouait : le cookie doit suivre,
  // sinon le mode enfant désignerait un profil qui n'existe plus.
  if ((await getActiveChildId(userId)) === childId) {
    await clearActiveChildId();
  }

  redirect('/espace-parent/enfants?ok=children.deleted');
}

/** « Qui joue ? » : choix du profil actif, puis entrée en mode enfant. */
export async function selectChildAction(formData: FormData): Promise<void> {
  const childId = String(formData.get('child_id') ?? '');

  const { client, userId } = await requireOnboardedParent();

  // On vérifie que ce profil appartient bien à la famille avant de l'inscrire
  // dans un cookie. La RLS le garantit déjà à la lecture ; ce contrôle évite
  // simplement de promener un identifiant qui ne donnera jamais rien.
  const { data } = await client.from('children').select('id').eq('id', childId).maybeSingle();
  if (!data) redirect('/qui-joue?e=error.forbidden');

  await setActiveChildId(userId, childId);

  // Entrer en mode enfant REFERME l'espace parent. Sans cela, la fenêtre de
  // trente minutes ouverte par la connexion survivait au passage en mode
  // enfant : l'enfant revenait à « qui joue ? », cliquait « espace parent »,
  // et entrait sans code. Le verrou est posé ici ET constaté par la page
  // /enfant, pour couvrir aussi une entrée directe par l'URL.
  await lockParentArea();

  redirect('/enfant');
}
