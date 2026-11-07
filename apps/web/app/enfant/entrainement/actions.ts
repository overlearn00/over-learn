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
 */
export async function startSessionAction(formData: FormData): Promise<void> {
  const subjectCode = String(formData.get('subject_code') ?? '');
  const kind = String(formData.get('kind') ?? 'practice');
  const textId = String(formData.get('text_id') ?? '');
  const { client, userId } = await requireOnboardedParent();

  const childId = await getActiveChildId(userId);
  if (!childId) redirect('/qui-joue');

  const { data: child } = await client
    .from('children')
    .select('level_code')
    .eq('id', childId)
    .maybeSingle();

  if (!child) redirect('/qui-joue');

  // `exactOptionalPropertyTypes` : une clé absente et une clé à `undefined` ne
  // sont pas la même chose. On omet, on ne remplit pas de vide.
  const { data, error } = await client.rpc('start_attempt_session', {
    p_child_id: childId,
    p_kind: kind === 'placement' ? 'placement' : 'practice',
    p_level_code: child.level_code,
    ...(subjectCode ? { p_subject_code: subjectCode } : {}),
    ...(textId ? { p_text_id: textId } : {}),
  });

  if (error || !data) redirect(`/enfant/entrainement?e=${rpcErrorKey(error)}`);

  redirect(`/enfant/serie/${data}`);
}
