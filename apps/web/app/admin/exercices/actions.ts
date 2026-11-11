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
import { refused, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { fromLocalInput } from '@/lib/publish-at';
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
 *
 * UN REFUS RÉPOND, IL NE REDIRIGE PLUS (recette du 11 novembre 2026, n° 4).
 * L'ancienne version renvoyait sur `?e=clé` : la page se reconstruisait depuis
 * la base, et une consigne de quinze lignes refusée pour une proposition
 * manquante était perdue. Les valeurs reviennent maintenant dans la réponse de
 * l'action — rien n'est stocké nulle part (voir lib/form-state.ts).
 */

const LIST = '/admin/exercices';

/**
 * La date de mise en ligne, telle que la base doit la recevoir.
 *
 * Absente du formulaire (traduction, création) : on ne touche à rien. Un
 * `null` écrit par accident effacerait une rentrée réglée la semaine d'avant.
 */
function publishAtPatch(
  formData: FormData,
  timeZone: string,
): { publish_at: string | null } | 'invalid' | null {
  if (!formData.has('publish_at')) return null;

  const parsed = fromLocalInput(String(formData.get('publish_at') ?? ''), timeZone);
  if (parsed.kind === 'invalid') return 'invalid';
  return { publish_at: parsed.kind === 'empty' ? null : parsed.value };
}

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
 * Ce qui repart vers le formulaire après un refus.
 *
 * Tout ce qui a été tapé, rien d'autre : aucun secret ne transite par un
 * formulaire d'exercice, donc tout revient. Les listes déroulantes y sont
 * aussi, sinon la matière et le niveau choisis retomberaient sur leur premier
 * élément — une bonne façon de ranger un exercice de quatrième en CP.
 */
function typedValues(formData: FormData, parsed: Parsed): Record<string, string> {
  const values: Record<string, string> = {
    prompt: parsed.prompt,
    explanation: parsed.explanation,
    correct: parsed.correct,
  };

  parsed.labels.forEach((label, index) => {
    values[`choice_${index}`] = label;
  });

  for (const name of ['type', 'subject_code', 'level_code', 'text_id', 'publish_at']) {
    const value = formData.get(name);
    if (value !== null) values[name] = String(value);
  }

  return values;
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

export async function createExerciseAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const parsed = parse(formData);
  const type = formData.get('type');
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');
  const textId = String(formData.get('text_id') ?? '');

  const { client, userId } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  if (!isExerciseType(type)) return no('error.generic');
  if (parsed.prompt.length === 0 || parsed.explanation.length === 0) {
    return no('admin.error.frRequired');
  }
  if (parsed.filled < 2) return no('admin.error.choices');
  if (type === 'comprehension' && textId.length === 0) {
    return no('admin.error.comprehensionNeedsText');
  }

  const correct = correctAfterCompaction(parsed.labels, parsed.correct);
  if (!correct) return no('admin.error.correct');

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

  if (error || !data) return no(dbErrorKey(error));

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateExerciseAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);

  const { client, state } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  const schedule = publishAtPatch(formData, state.timezone);
  if (schedule === 'invalid') return no('admin.error.publishAt');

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
    return no('admin.error.frRequired');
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

  if (parsed.lang === 'fr' && parsed.filled < 2) return no('admin.error.choices');

  const content = writeExerciseBody(current.content, parsed.lang, {
    prompt: parsed.prompt,
    explanation: parsed.explanation,
    labels,
  });

  // La bonne réponse ne se règle qu'en français : elle désigne une position,
  // pas un mot, et la changer depuis l'anglais serait un piège.
  const patch: {
    content: NonNullable<Json>;
    correct_choice_id?: string;
    subject_code?: string;
    level_code?: string;
    text_id?: string | null;
  } = { content };

  if (parsed.lang === 'fr') {
    const correct = correctAfterCompaction(parsed.labels, parsed.correct);
    if (!correct) return no('admin.error.correct');
    patch.correct_choice_id = correct;

    /*
      LE CLASSEMENT SE CORRIGE (recette du 11 novembre 2026, n° 5).

      La matière, le niveau et le texte lié ne se réglaient qu'à la création.
      Une matière choisie de travers condamnait l'exercice : il fallait le
      retaper ailleurs et archiver le premier. Le motif invoqué — « les
      tentatives déjà enregistrées deviendraient incomparables » — vaut pour le
      TYPE, qui change la nature de la question ; pas pour un rangement.

      Ces champs n'existent que dans le formulaire français : une traduction ne
      range pas un exercice. Absents, ils ne sont pas écrits.
    */
    const subjectCode = String(formData.get('subject_code') ?? '');
    const levelCode = String(formData.get('level_code') ?? '');
    if (subjectCode.length > 0) patch.subject_code = subjectCode;
    if (levelCode.length > 0) patch.level_code = levelCode;

    if (formData.has('text_id')) {
      const textId = String(formData.get('text_id') ?? '');
      // Une question de compréhension sans texte serait posée sur un passage
      // que l'enfant n'a pas : la base refuse, autant le dire ici.
      const type = formData.get('type');
      if (isExerciseType(type) && type === 'comprehension' && textId.length === 0) {
        return no('admin.error.comprehensionNeedsText');
      }
      patch.text_id = textId.length > 0 ? textId : null;
    }
  }

  const { error } = await client
    .from('exercises')
    .update({ ...patch, ...(schedule ?? {}) })
    .eq('id', id);
  if (error) return no(dbErrorKey(error));

  redirect(`${LIST}/${id}?lang=${parsed.lang}&ok=admin.saved`);
}
