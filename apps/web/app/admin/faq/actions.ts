'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, rpcErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, typedFields, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';
import { mergeLanguages } from '@/lib/translatable';

/**
 * ÉCRITURE DES QUESTIONS FRÉQUENTES — rôle éditorial.
 *
 * Les règles sont en base, pas ici : la RLS dit qui écrit, les contraintes
 * `faq_items_question_fr` et `faq_items_answer_fr` exigent le français, et
 * `move_faq_item` échange deux rangs en verrouillant les deux lignes. Ces
 * actions traduisent une saisie en écriture, et un refus en phrase lisible.
 *
 * L'ORDRE N'EST PAS CALCULÉ ICI. Côté formules, l'échange de deux rangs est
 * écrit en TypeScript : deux lectures, deux écritures, et un classement
 * reconstitué dans l'application. Cela marche sur le web et nulle part
 * ailleurs. La FAQ appelle une fonction SQL : iOS et Android réordonneront
 * avec le même appel, et deux éditeurs qui cliquent en même temps ne peuvent
 * pas inverser la même paire deux fois.
 *
 * LA SUPPRESSION N'EST PAS ICI : elle passe par `deleteContentAction`, comme
 * pour tout contenu, depuis la liste comme depuis la fiche. `delete_content`
 * vérifie que la question n'a jamais été publiée, et l'inscrit au journal.
 */

const PAGE = '/admin/faq';

function text(formData: FormData, name: string): string {
  return String(formData.get(name) ?? '').trim();
}

function withQuery(path: string, key: string, value: string): string {
  return `${path}${path.includes('?') ? '&' : '?'}${key}=${value}`;
}

export async function saveFaqItemAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = text(formData, 'id');
  const question = { fr: text(formData, 'question_fr'), en: text(formData, 'question_en') };
  const answer = { fr: text(formData, 'answer_fr'), en: text(formData, 'answer_en') };

  const { client, state } = await requireStaff(['admin', 'editor'], PAGE);
  const { t } = await getPage(client, state.locale);
  const no = (key: string): FormState => refused(previous, t(key), typedFields(formData));

  // Le français est la référence du produit : une question sans français
  // s'afficherait vide pour presque tous les visiteurs. La base refuse aussi,
  // mais son message parle de contrainte.
  if (question.fr.length === 0 || answer.fr.length === 0) return no('admin.error.frRequired');

  if (id) {
    // Relue avant d'écrire : l'écran ne montre que le français et l'anglais, et
    // la réécrire avec ces deux-là effacerait toutes les autres langues.
    const { data: current } = await client
      .from('faq_items')
      .select('question, answer')
      .eq('id', id)
      .maybeSingle();

    if (!current) return no('error.OL034');

    const refusal = writeErrorKey(
      await client
        .from('faq_items')
        .update({
          question: mergeLanguages(current.question, question) ?? question,
          answer: mergeLanguages(current.answer, answer) ?? answer,
        })
        .eq('id', id)
        .select('id'),
    );
    if (refusal) return no(refusal);
  } else {
    /*
      LE RANG D'UNE NOUVELLE QUESTION : À LA FIN.

      Une question créée avec `sort_order = 0` arriverait AVANT les questions
      déjà posées — et une FAQ est un ordre voulu, pas un tas. On prend donc le
      rang le plus haut et on ajoute dix : les rangs restent espacés, donc deux
      échanges successifs n'ont pas besoin de renuméroter toute la liste.
    */
    const { data: last } = await client
      .from('faq_items')
      .select('sort_order')
      .order('sort_order', { ascending: false })
      .limit(1)
      .maybeSingle();

    const { error } = await client.from('faq_items').insert({
      question: mergeLanguages(null, question) ?? question,
      answer: mergeLanguages(null, answer) ?? answer,
      sort_order: (last?.sort_order ?? 0) + 10,
    });
    if (error) return no(dbErrorKey(error));
  }

  redirect(withQuery(PAGE, 'ok', 'admin.faq.saved'));
}

export async function moveFaqItemAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  const direction = text(formData, 'direction');

  if (id.length === 0 || (direction !== 'up' && direction !== 'down')) {
    redirect(withQuery(PAGE, 'e', 'error.generic'));
  }

  const { client } = await requireStaff(['admin', 'editor'], PAGE);
  const { error } = await client.rpc('move_faq_item', { p_id: id, p_direction: direction });

  if (error) redirect(withQuery(PAGE, 'e', rpcErrorKey(error)));
  redirect(withQuery(PAGE, 'ok', 'admin.faq.moved'));
}
