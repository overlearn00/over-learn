'use server';

import { redirect } from 'next/navigation';
import type { Json } from '@over-learn/db';
import {
  CHOICE_IDS,
  isEditLang,
  isExerciseType,
  MAX_CHOICES,
  readExerciseBody,
  writeExerciseBody,
  type EditLang,
} from '@/lib/admin';
import { dbErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * ÉCRITURE D'UN EXERCICE.
 *
 * Ce que cette action vérifie, et pourquoi elle le vérifie ici : les erreurs de
 * SAISIE, celles dont la cause est une case mal remplie. Deux propositions
 * minimum, une bonne réponse qui désigne une proposition existante, un
 * français non vide. Les dire à l'écran évite un aller-retour inutile vers la
 * base pour entendre « contrainte violée ».
 *
 * Ce qu'elle ne vérifie PAS : le droit de publier, la légalité de la
 * transition, la complétude exigée pour publier. Tout cela vit en base, et le
 * refus remonte traduit. Si cette action disparaissait, aucune règle ne
 * s'évaporerait avec elle.
 */

const LIST = '/admin/exercices';

/** Les propositions remplies, dans l'ordre des champs du formulaire. */
function readLabels(formData: FormData): string[] {
  return Array.from({ length: MAX_CHOICES }, (_, index) =>
    String(formData.get(`choice_${index}`) ?? '').trim(),
  );
}

interface Parsed {
  lang: EditLang;
  prompt: string;
  explanation: string;
  labels: string[];
  filled: number;
  correct: string;
}

function parse(formData: FormData): Parsed {
  const raw = formData.get('lang');
  const labels = readLabels(formData);

  return {
    lang: isEditLang(raw) ? raw : 'fr',
    prompt: String(formData.get('prompt') ?? '').trim(),
    explanation: String(formData.get('explanation') ?? '').trim(),
    labels,
    filled: labels.filter((label) => label.length > 0).length,
    correct: String(formData.get('correct') ?? ''),
  };
}

/**
 * Les champs vides au milieu sont tolérés à la saisie mais tassés à
 * l'écriture : si la proposition 2 est vide et la 3 remplie, l'identifiant de
 * la 3 devient `b`. C'est pour cela que la bonne réponse est recalculée à
 * partir de la POSITION cochée, et non du caractère.
 */
function correctAfterCompaction(labels: string[], correct: string): string | null {
  const chosen = CHOICE_IDS.indexOf(correct as (typeof CHOICE_IDS)[number]);
  if (chosen < 0 || (labels[chosen] ?? '').length === 0) return null;

  const rank = labels.slice(0, chosen + 1).filter((label) => label.length > 0).length - 1;
  return CHOICE_IDS[rank] ?? null;
}

export async function createExerciseAction(formData: FormData): Promise<void> {
  const parsed = parse(formData);
  const type = formData.get('type');
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');
  const textId = String(formData.get('text_id') ?? '');

  const back = `${LIST}/nouveau`;

  if (!isExerciseType(type)) redirect(`${back}?e=error.generic`);
  if (parsed.prompt.length === 0 || parsed.explanation.length === 0) {
    redirect(`${back}?e=admin.error.frRequired`);
  }
  if (parsed.filled < 2) redirect(`${back}?e=admin.error.choices`);
  if (type === 'comprehension' && textId.length === 0) {
    redirect(`${back}?e=admin.error.comprehensionNeedsText`);
  }

  const correct = correctAfterCompaction(parsed.labels, parsed.correct);
  if (!correct) redirect(`${back}?e=admin.error.correct`);

  const { client, userId } = await requireStaff();

  // Un exercice naît TOUJOURS en brouillon. Le formulaire n'offre donc pas le
  // choix : publier est un geste séparé, qui passe par la garde de statut.
  const { data, error } = await client
    .from('exercises')
    .insert({
      type,
      subject_code: subjectCode,
      level_code: levelCode,
      text_id: textId.length > 0 ? textId : null,
      content: writeExerciseBody(null, 'fr', {
        prompt: parsed.prompt,
        explanation: parsed.explanation,
        labels: parsed.labels,
      }),
      correct_choice_id: correct,
      created_by: userId,
    })
    .select('id')
    .single();

  if (error || !data) redirect(`${back}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateExerciseAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);
  const back = `${LIST}/${id}?lang=${parsed.lang}`;

  const { client } = await requireStaff();

  // On ne demande QUE `content`. `correct_choice_id` n'est pas lisible dans la
  // table — l'audit de la phase 2 a retiré ce privilège de colonne, parce
  // qu'un enfant connecté pouvait lire la bonne réponse avant de répondre.
  // Le demander ici ferait échouer toute la requête avec un refus de
  // privilège, et l'écran annoncerait « élément introuvable » sur un exercice
  // qui existe.
  const { data: current } = await client
    .from('exercises')
    .select('content')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  // Le français est la langue de repli de tout le produit : le vider rendrait
  // l'exercice inaffichable, y compris pour un enfant qui lit en anglais.
  if (parsed.lang === 'fr' && (parsed.prompt.length === 0 || parsed.explanation.length === 0)) {
    redirect(`${back}&e=admin.error.frRequired`);
  }

  // Les identifiants de proposition viennent du français. Une autre langue
  // traduit des étiquettes, elle ne change pas la structure.
  const reference = readExerciseBody(current.content, 'fr');
  const labels =
    parsed.lang === 'fr'
      ? parsed.labels
      : parsed.labels.map((label, index) =>
          (reference?.choices[index]?.label ?? '').length > 0 ? label : '',
        );

  if (parsed.lang === 'fr' && parsed.filled < 2) redirect(`${back}&e=admin.error.choices`);

  const content = writeExerciseBody(current.content, parsed.lang, {
    prompt: parsed.prompt,
    explanation: parsed.explanation,
    labels,
  });

  // La bonne réponse ne se règle qu'en français : elle désigne une position,
  // pas un mot, et la changer depuis l'anglais serait un piège.
  const patch: { content: NonNullable<Json>; correct_choice_id?: string } = { content };

  if (parsed.lang === 'fr') {
    const correct = correctAfterCompaction(parsed.labels, parsed.correct);
    if (!correct) redirect(`${back}&e=admin.error.correct`);
    patch.correct_choice_id = correct;
  }

  const { error } = await client.from('exercises').update(patch).eq('id', id);
  if (error) redirect(`${back}&e=${dbErrorKey(error)}`);

  redirect(`${back}&ok=admin.saved`);
}
