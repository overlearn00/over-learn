'use server';

import { redirect } from 'next/navigation';
import {
  isEditLang,
  isLessonSectionKind,
  MAX_LESSON_SECTIONS,
  missingSectionParts,
  writeLessonBody,
  type EditLang,
  type LessonBody,
} from '@/lib/admin';
import { dbErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { fromLocalInput } from '@/lib/publish-at';
import { requireStaff } from '@/lib/staff';
import type { Translator } from '@over-learn/i18n';

/**
 * ÉCRITURE D'UNE LEÇON.
 *
 * Même partage qu'ailleurs : les erreurs de SAISIE sont dites ici, les RÈGLES
 * restent en base. Le schéma JSON refuse une section incomplète, la garde de
 * publication refuse une leçon sans résumé, et les deux s'appliqueront à iOS et
 * Android sans être réécrites.
 *
 * Ce qui est vérifié ici, et seulement cela : le `slug`, parce qu'il entre dans
 * l'adresse publique de la page — un slug avec un espace ou un accent donnerait
 * un lien cassé, et le changer après coup casse les liens déjà partagés ; et la
 * présence du français, pour pouvoir la dire en une phrase lisible plutôt que
 * par un code d'erreur de contrainte.
 *
 * UN REFUS RÉPOND, IL NE REDIRIGE PLUS (recette du 11 novembre 2026, n° 4) :
 * une leçon de six sections perdue pour un slug mal formé, c'était une
 * après-midi de travail. Les valeurs reviennent dans la réponse de l'action
 * (voir lib/form-state.ts).
 */

const LIST = '/admin/lecons';

/** Minuscules, chiffres et tirets : ce qui survit à un copier-coller dans un message. */
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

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

interface Parsed {
  lang: EditLang;
  heading: string;
  body: LessonBody;
}

/**
 * Lit les emplacements de section du formulaire, dans l'ordre.
 *
 * Les emplacements vides sont conservés ICI et retirés par `writeLessonBody` :
 * un trou au milieu ne doit pas décaler les sections suivantes, parce que
 * l'autrice voit des numéros à l'écran et s'attend à ce qu'ils correspondent.
 */
function parse(formData: FormData): Parsed {
  const raw = formData.get('lang');
  const sections = Array.from({ length: MAX_LESSON_SECTIONS }, (_, index) => {
    const number = index + 1;
    const kind = formData.get(`section_kind_${number}`);
    return {
      heading: String(formData.get(`section_heading_${number}`) ?? '').trim(),
      body: String(formData.get(`section_body_${number}`) ?? '').trim(),
      kind: isLessonSectionKind(kind) ? kind : null,
    };
  });

  return {
    lang: isEditLang(raw) ? raw : 'fr',
    heading: String(formData.get('heading') ?? '').trim(),
    body: {
      summary: String(formData.get('summary') ?? '').trim(),
      sections,
    },
  };
}

/** Remplace une langue dans un champ traduisible, en gardant les autres. */
function mergeTitle(existing: unknown, lang: EditLang, value: string): Record<string, string> {
  const byLang = ((existing as Record<string, string> | null) ?? {}) as Record<string, string>;
  // Une langue vidée est RETIRÉE, pas écrite vide : la cascade de repli doit
  // voir un trou et retomber sur le français, pas afficher un blanc.
  if (value.length === 0) {
    return Object.fromEntries(Object.entries(byLang).filter(([code]) => code !== lang));
  }
  return { ...byLang, [lang]: value };
}

/** Ce qui repart vers le formulaire après un refus. Aucun secret ici. */
function typedValues(formData: FormData, parsed: Parsed): Record<string, string> {
  const values: Record<string, string> = {
    heading: parsed.heading,
    summary: parsed.body.summary,
  };

  parsed.body.sections.forEach((section, index) => {
    const number = index + 1;
    values[`section_heading_${number}`] = section.heading;
    values[`section_body_${number}`] = section.body;
    values[`section_kind_${number}`] = section.kind ?? '';
  });

  for (const name of ['slug', 'subject_code', 'level_code', 'media_id', 'publish_at']) {
    const value = formData.get(name);
    if (value !== null) values[name] = String(value);
  }

  return values;
}

/**
 * Une section à moitié remplie, ou `null`.
 *
 * Elle était retirée à l'enregistrement : un titre tapé sans son contenu
 * disparaissait, et l'écran disait « enregistré ». Le refus nomme le premier
 * champ vide, et chacun porte son reproche.
 */
function incompleteSections(
  parsed: Parsed,
  t: Translator,
): { message: string; errors: Record<string, string> } | null {
  const missing = missingSectionParts(parsed.body.sections);
  const [first] = missing;
  if (!first) return null;

  const required = t('common.required');
  const label = t(`admin.lesson.section.${first.part}`, { number: first.number });
  return {
    message: `${label} · ${required}`,
    errors: Object.fromEntries(
      missing.map(({ number, part }) => [`section_${part}_${number}`, required]),
    ),
  };
}

function hasFrenchContent(parsed: Parsed): boolean {
  return (
    parsed.heading.length > 0 &&
    parsed.body.summary.length > 0 &&
    parsed.body.sections.some((section) => section.heading.length > 0 && section.body.length > 0)
  );
}

export async function createLessonAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const parsed = parse(formData);
  const slug = String(formData.get('slug') ?? '').trim();
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');

  const { client, userId } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  if (!SLUG.test(slug)) return no('admin.error.slug');

  const incomplete = incompleteSections(parsed, t);
  if (incomplete) return refused(previous, incomplete.message, values, incomplete.errors);

  if (!hasFrenchContent(parsed)) return no('admin.error.frRequired');

  const { data, error } = await client
    .from('lessons')
    .insert({
      slug,
      subject_code: subjectCode,
      level_code: levelCode,
      title: { fr: parsed.heading },
      content: writeLessonBody(null, 'fr', parsed.body),
      created_by: userId,
    })
    .select('id')
    .single();

  if (error || !data) return no(dbErrorKey(error));

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateLessonAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);
  // Champ absent du formulaire d'une autre langue : `null` effacerait l'image,
  // alors qu'on voulait seulement traduire un titre.
  const hasMedia = formData.has('media_id');
  const mediaId = String(formData.get('media_id') ?? '');

  const { client, state } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  const schedule = publishAtPatch(formData, state.timezone);
  if (schedule === 'invalid') return no('admin.error.publishAt');

  const { data: current } = await client
    .from('lessons')
    .select('title, content')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  const incomplete = incompleteSections(parsed, t);
  if (incomplete) return refused(previous, incomplete.message, values, incomplete.errors);

  // Vider le français rendrait la leçon illisible pour tout le monde, y compris
  // pour un enfant qui lit en anglais : c'est la langue de repli.
  if (parsed.lang === 'fr' && !hasFrenchContent(parsed)) {
    return no('admin.error.frRequired');
  }

  const refusal = writeErrorKey(
    await client
      .from('lessons')
      .update({
        title: mergeTitle(current.title, parsed.lang, parsed.heading),
        content: writeLessonBody(current.content, parsed.lang, parsed.body),
        ...(schedule ?? {}),
        ...(hasMedia ? { media_id: mediaId.length > 0 ? mediaId : null } : {}),
      })
      .eq('id', id)
      .select('id'),
  );
  if (refusal) return no(refusal);

  redirect(`${LIST}/${id}?lang=${parsed.lang}&ok=admin.saved`);
}
