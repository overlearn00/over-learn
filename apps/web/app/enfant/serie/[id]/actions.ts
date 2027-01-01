'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import { requireOnboardedParent } from '@/lib/session';

/** La borne de `attempts_elapsed_sane`. */
const ONE_DAY_MS = 86_400_000;

/**
 * Répondre à une question.
 *
 * Le client envoie le choix coché, jamais « j'ai bon ». C'est
 * `record_attempt` qui compare au contenu de l'exercice publié, compte les
 * essais et refuse au-delà du réglage. Un navigateur modifié ne peut donc pas
 * s'accorder une bonne réponse : il n'a aucun privilège d'écriture sur la
 * table, et la justesse ne lui appartient pas.
 *
 * UNE QUESTION RETIRÉE PENDANT LA SÉRIE NE FERME PLUS LA SÉRIE — ET C'EST LA
 * BASE QUI LE SAIT. Si Aïda dépublie ou archive un exercice pendant qu'un
 * enfant est dessus, la question est sautée et la série continue. C'était, ici
 * même, un enchaînement écrit en TypeScript : on reconnaissait le code OL012
 * et on rappelait `record_attempt` avec `p_outcome = 'skipped'`. Une règle de
 * produit dans un client, donc à réécrire en Swift et en Kotlin, avec la
 * reconnaissance du code d'erreur — et un enfant qui perd sa série entière le
 * jour où l'un des trois l'oublie (défaut n° 1 de la recette du 11 novembre
 * 2026).
 *
 * `p_skip_if_unpublished` porte cette règle en base
 * (`20261129110000_skip_unpublished_and_level_from_child.sql`) : un appel, une
 * transaction, et un retour qui dit `outcome = 'skipped'`. L'écran n'a plus
 * qu'à lire ce que la base a décidé.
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
    p_skip_if_unpublished: true,
    // Le temps annoncé par le navigateur sert au confort de lecture du parent,
    // jamais à accorder quoi que ce soit. La base REFUSE plus d'un jour : un
    // onglet oublié partirait avec sa réponse, donc ce temps-là ne part pas.
    ...(elapsed > 0 && elapsed <= ONE_DAY_MS ? { p_client_elapsed_ms: Math.trunc(elapsed) } : {}),
  });

  if (error) redirect(`${back}?e=${rpcErrorKey(error)}`);

  const result = data as {
    is_correct: boolean;
    tries_left: number;
    outcome: string;
  } | null;

  /*
    La question a été écartée par la base. Le message est neutre et passé : ce
    n'est ni une panne ni une faute de l'enfant. Et une question sautée ne
    compte dans aucun chiffre — `child_metrics` n'agrège que les réponses.
  */
  if (result?.outcome === 'skipped') redirect(`${back}?i=practice.skipped`);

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
