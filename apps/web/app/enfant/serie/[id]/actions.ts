'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import { requireOnboardedParent } from '@/lib/session';

/**
 * Répondre à une question.
 *
 * Le client envoie le choix coché, jamais « j'ai bon ». C'est
 * `record_attempt` qui compare au contenu de l'exercice publié, compte les
 * essais et refuse au-delà du réglage. Un navigateur modifié ne peut donc pas
 * s'accorder une bonne réponse : il n'a aucun privilège d'écriture sur la
 * table, et la justesse ne lui appartient pas.
 */
export async function answerAction(formData: FormData): Promise<void> {
  const sessionId = String(formData.get('session_id') ?? '');
  const exerciseId = String(formData.get('exercise_id') ?? '');
  const choiceId = String(formData.get('choice_id') ?? '');
  const elapsed = Number(formData.get('elapsed_ms') ?? 0);

  const back = `/enfant/serie/${sessionId}`;

  if (!choiceId) redirect(`${back}?e=practice.choose.answer`);

  const { client } = await requireOnboardedParent();

  const { data, error } = await client.rpc('record_attempt', {
    p_session_id: sessionId,
    p_exercise_id: exerciseId,
    p_choice_id: choiceId,
    p_item_index: 0,
    p_hints_used: 0,
    p_outcome: 'answered',
    // Le temps annoncé par le navigateur sert au confort de lecture du parent,
    // jamais à accorder quoi que ce soit. Une valeur absurde est bornée en base.
    ...(Number.isFinite(elapsed) && elapsed > 0
      ? { p_client_elapsed_ms: Math.trunc(elapsed) }
      : {}),
  });

  if (error) redirect(`${back}?e=${rpcErrorKey(error)}`);

  const result = data as { is_correct: boolean; tries_left: number } | null;
  const outcome = result?.is_correct ? 'correct' : 'wrong';

  redirect(`${back}?f=${outcome}&x=${exerciseId}&left=${result?.tries_left ?? 0}`);
}

/**
 * Clore la série. La date de fin est posée par la base, sur l'heure applicative.
 *
 * `next` existe depuis la revue de la phase D : l'écran de fin propose une
 * étape suivante (« Faire une autre série »), et cette étape doit d'abord
 * FERMER la série en cours. Sans destination, l'élève repartait toujours sur
 * « Mes progrès », quel que soit le bouton touché. La destination est ramenée à
 * un chemin de notre propre site (lib/safe-next.ts) : un `next` forgé ne peut
 * pas emmener un enfant ailleurs.
 */
export async function endSessionAction(formData: FormData): Promise<void> {
  const sessionId = String(formData.get('session_id') ?? '');
  const next = internalPath(formData.get('next'), '/enfant/progres');
  const { client } = await requireOnboardedParent();

  const { error } = await client.rpc('end_attempt_session', {
    p_session_id: sessionId,
    p_result: {},
  });

  if (error) redirect(`/enfant/serie/${sessionId}?e=${rpcErrorKey(error)}`);

  redirect(next);
}
