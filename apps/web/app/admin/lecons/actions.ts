'use server';

import { redirect } from 'next/navigation';
import {
  isEditLang,
  isLessonSectionKind,
  MAX_LESSON_SECTIONS,
  writeLessonBody,
  type EditLang,
  type LessonBody,
} from '@/lib/admin';
import { dbErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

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
 */

const LIST = '/admin/lecons';

/** Minuscules, chiffres et tirets : ce qui survit à un copier-coller dans un message. */
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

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

function hasFrenchContent(parsed: Parsed): boolean {
  return (
    parsed.heading.length > 0 &&
    parsed.body.summary.length > 0 &&
    parsed.body.sections.some((section) => section.heading.length > 0 && section.body.length > 0)
  );
}

export async function createLessonAction(formData: FormData): Promise<void> {
  const parsed = parse(formData);
  const slug = String(formData.get('slug') ?? '').trim();
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');

  const back = `${LIST}/nouveau`;

  if (!SLUG.test(slug)) redirect(`${back}?e=admin.error.slug`);
  if (!hasFrenchContent(parsed)) redirect(`${back}?e=admin.error.frRequired`);

  const { client, userId } = await requireStaff();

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

  if (error || !data) redirect(`${back}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateLessonAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);
  // Champ absent du formulaire d'une autre langue : `null` effacerait l'image,
  // alors qu'on voulait seulement traduire un titre.
  const hasMedia = formData.has('media_id');
  const mediaId = String(formData.get('media_id') ?? '');
  const back = `${LIST}/${id}?lang=${parsed.lang}`;

  const { client } = await requireStaff();

  const { data: current } = await client
    .from('lessons')
    .select('title, content')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  // Vider le français rendrait la leçon illisible pour tout le monde, y compris
  // pour un enfant qui lit en anglais : c'est la langue de repli.
  if (parsed.lang === 'fr' && !hasFrenchContent(parsed)) {
    redirect(`${back}&e=admin.error.frRequired`);
  }

  const { error } = await client
    .from('lessons')
    .update({
      title: mergeTitle(current.title, parsed.lang, parsed.heading),
      content: writeLessonBody(current.content, parsed.lang, parsed.body),
      ...(hasMedia ? { media_id: mediaId.length > 0 ? mediaId : null } : {}),
    })
    .eq('id', id);

  if (error) redirect(`${back}&e=${dbErrorKey(error)}`);

  redirect(`${back}&ok=admin.saved`);
}
