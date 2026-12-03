'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { getActiveChildId, requireOnboardedParent } from '@/lib/session';

/**
 * Ouvrir une série d'exercices.
 *
 * Ici on ne fait qu'appeler la base : c'est `start_attempt_session` qui vérifie
 * que l'enfant appartient bien au compte, et qui pose la date sur l'heure
 * applicative. Refaire ce contrôle en TypeScript donnerait une règle de plus à
 * maintenir, appliquée sur un client sur trois.
 *
 * LE NIVEAU N'EST PLUS ANNONCÉ PAR LE CLIENT. L'action lisait
 * `children.level_code` pour le repasser en `p_level_code` : un aller-retour
 * pour rendre à la base ce qu'elle sait déjà — elle reçoit l'identifiant de
 * l'enfant — et, plus gênant, une valeur que le client POUVAIT forger. La
 * fonction vérifiait la filiation de l'enfant, pas l'accord entre l'enfant et
 * le niveau annoncé, et le niveau de la série choisit les exercices posés.
 * Depuis `20261129110000_skip_unpublished_and_level_from_child.sql`, le niveau
 * vient de l'enfant et un désaccord est refusé (OL069).
 */
export async function startSessionAction(formData: FormData): Promise<void> {
  const subjectCode = String(formData.get('subject_code') ?? '');
  const kind = String(formData.get('kind') ?? 'practice');
  const textId = String(formData.get('text_id') ?? '');
  const { client, userId } = await requireOnboardedParent();

  const childId = await getActiveChildId(userId);
  if (!childId) redirect('/qui-joue');

  // `exactOptionalPropertyTypes` : une clé absente et une clé à `undefined` ne
  // sont pas la même chose. On omet, on ne remplit pas de vide.
  const { data, error } = await client.rpc('start_attempt_session', {
    p_child_id: childId,
    p_kind: kind === 'placement' ? 'placement' : 'practice',
    ...(subjectCode ? { p_subject_code: subjectCode } : {}),
    ...(textId ? { p_text_id: textId } : {}),
  });

  /*
    LE PROFIL A DISPARU DEPUIS QUE CET APPAREIL L'A CHOISI. La lecture de
    `children` qu'on vient de retirer servait aussi à cela : un enfant supprimé
    sur un autre appareil laisse derrière lui un cookie qui le désigne encore.
    La base répond alors OL010 — « profil inconnu ou hors de ce compte » — et la
    bonne suite n'est pas un message d'erreur sur un écran d'entraînement vide,
    c'est la page « qui joue ? ». Ce n'est pas une règle, c'est une navigation :
    la décision du refus, elle, reste entière en base.
  */
  if (error && rpcErrorKey(error) === 'error.OL010') redirect('/qui-joue');

  if (error || !data) redirect(`/enfant/entrainement?e=${rpcErrorKey(error)}`);

  redirect(`/enfant/serie/${data}`);
}
