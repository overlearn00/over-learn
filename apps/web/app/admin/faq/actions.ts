'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, rpcErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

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
 */

const PAGE = '/admin/faq';

function text(formData: FormData, name: string): string {
  return String(formData.get(name) ?? '').trim();
}

function withQuery(path: string, key: string, value: string): string {
  return `${path}${path.includes('?') ? '&' : '?'}${key}=${value}`;
}

export async function saveFaqItemAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  const questionFr = text(formData, 'question_fr');
  const questionEn = text(formData, 'question_en');
  const answerFr = text(formData, 'answer_fr');
  const answerEn = text(formData, 'answer_en');

  // Le français est la référence du produit : une question sans français
  // s'afficherait vide pour presque tous les visiteurs. La base refuse aussi,
  // mais son message parle de contrainte.
  if (questionFr.length === 0 || answerFr.length === 0) {
    redirect(withQuery(PAGE, 'e', 'admin.error.frRequired'));
  }

  const { client } = await requireStaff(['admin', 'editor'], PAGE);

  const row = {
    question: questionEn ? { fr: questionFr, en: questionEn } : { fr: questionFr },
    answer: answerEn ? { fr: answerFr, en: answerEn } : { fr: answerFr },
  };

  if (id) {
    const { error } = await client.from('faq_items').update(row).eq('id', id);
    if (error) redirect(withQuery(PAGE, 'e', dbErrorKey(error)));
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

    const { error } = await client
      .from('faq_items')
      .insert({ ...row, sort_order: (last?.sort_order ?? 0) + 10 });
    if (error) redirect(withQuery(PAGE, 'e', dbErrorKey(error)));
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

/**
 * SUPPRESSION — et non « retrait de la vente » comme pour une formule.
 *
 * La différence est réelle : une formule supprimée laisserait des abonnés
 * rattachés à rien, une question supprimée ne laisse rien derrière elle. Le
 * geste reste irréversible, donc l'écran le dit à côté du bouton et propose
 * l'alternative : remettre en brouillon retire la question du site en la
 * gardant.
 */
export async function deleteFaqItemAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  if (id.length === 0) redirect(withQuery(PAGE, 'e', 'error.generic'));

  const { client } = await requireStaff(['admin', 'editor'], PAGE);
  const { error } = await client.from('faq_items').delete().eq('id', id);

  if (error) redirect(withQuery(PAGE, 'e', dbErrorKey(error)));
  redirect(withQuery(PAGE, 'ok', 'admin.faq.deleted'));
}
