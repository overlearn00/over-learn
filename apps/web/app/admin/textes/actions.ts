'use server';

import { redirect } from 'next/navigation';
import { isEditLang, type EditLang } from '@/lib/admin';
import { dbErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * ÉCRITURE D'UN TEXTE DE LECTURE.
 *
 * Même partage qu'ailleurs : les erreurs de saisie sont dites ici, les règles
 * restent en base. Le `slug` est la seule valeur qu'on vérifie vraiment, parce
 * qu'il entre dans l'adresse publique de la page : un slug avec un espace ou
 * un accent donnerait un lien cassé, et le changer après coup casse les liens
 * déjà partagés.
 */

const LIST = '/admin/textes';

/** Minuscules, chiffres et tirets : ce qui survit à un copier-coller dans un message. */
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

interface Parsed {
  lang: EditLang;
  heading: string;
  body: string;
}

function parse(formData: FormData): Parsed {
  const raw = formData.get('lang');
  return {
    lang: isEditLang(raw) ? raw : 'fr',
    heading: String(formData.get('heading') ?? '').trim(),
    body: String(formData.get('body') ?? '').trim(),
  };
}

/** Remplace une langue dans un champ traduisible, en gardant les autres. */
function merge(existing: unknown, lang: EditLang, value: string): Record<string, string> {
  const byLang = ((existing as Record<string, string> | null) ?? {}) as Record<string, string>;
  // Une langue vidée est RETIRÉE, pas écrite vide : la cascade de repli doit
  // voir un trou et retomber sur le français, pas afficher un blanc.
  if (value.length === 0) {
    return Object.fromEntries(Object.entries(byLang).filter(([code]) => code !== lang));
  }
  return { ...byLang, [lang]: value };
}

export async function createTextAction(formData: FormData): Promise<void> {
  const parsed = parse(formData);
  const slug = String(formData.get('slug') ?? '').trim();
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');
  const themeSlug = String(formData.get('theme_slug') ?? '');

  const back = `${LIST}/nouveau`;

  if (!SLUG.test(slug)) redirect(`${back}?e=admin.error.slug`);
  if (parsed.heading.length === 0 || parsed.body.length === 0) {
    redirect(`${back}?e=admin.error.frRequired`);
  }

  const { client, userId } = await requireStaff();

  const { data, error } = await client
    .from('texts')
    .insert({
      slug,
      subject_code: subjectCode,
      level_code: levelCode,
      theme_slug: themeSlug,
      title: { fr: parsed.heading },
      body: { fr: parsed.body },
      created_by: userId,
    })
    .select('id')
    .single();

  if (error || !data) redirect(`${back}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateTextAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);
  const themeSlug = String(formData.get('theme_slug') ?? '');
  // Champ absent du formulaire anglais : `null` effacerait l'image, alors
  // qu'on voulait seulement traduire un titre. On ne touche donc à
  // `media_id` que quand le champ est présent.
  const hasMedia = formData.has('media_id');
  const mediaId = String(formData.get('media_id') ?? '');
  const back = `${LIST}/${id}?lang=${parsed.lang}`;

  const { client } = await requireStaff();

  const { data: current } = await client
    .from('texts')
    .select('title, body')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  // Vider le français rendrait le texte illisible pour tout le monde, y
  // compris pour un enfant qui lit en anglais : c'est la langue de repli.
  if (parsed.lang === 'fr' && (parsed.heading.length === 0 || parsed.body.length === 0)) {
    redirect(`${back}&e=admin.error.frRequired`);
  }

  const { error } = await client
    .from('texts')
    .update({
      title: merge(current.title, parsed.lang, parsed.heading),
      body: merge(current.body, parsed.lang, parsed.body),
      ...(themeSlug.length > 0 ? { theme_slug: themeSlug } : {}),
      ...(hasMedia ? { media_id: mediaId.length > 0 ? mediaId : null } : {}),
    })
    .eq('id', id);

  if (error) redirect(`${back}&e=${dbErrorKey(error)}`);

  redirect(`${back}&ok=admin.saved`);
}
