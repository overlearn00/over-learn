'use server';

import { redirect } from 'next/navigation';
import { isEditLang, type EditLang } from '@/lib/admin';
import { dbErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { fromLocalInput } from '@/lib/publish-at';
import { requireStaff } from '@/lib/staff';

/**
 * ÉCRITURE D'UN TEXTE DE LECTURE.
 *
 * Même partage qu'ailleurs : les erreurs de saisie sont dites ici, les règles
 * restent en base. Le `slug` est la seule valeur qu'on vérifie vraiment, parce
 * qu'il entre dans l'adresse publique de la page : un slug avec un espace ou
 * un accent donnerait un lien cassé, et le changer après coup casse les liens
 * déjà partagés.
 *
 * C'est pour cela que le slug ne se corrige QU'EN BROUILLON (recette du
 * 11 novembre 2026, n° 5). Un brouillon n'a jamais été lu par personne : son
 * adresse n'a encore été partagée nulle part, et une faute de frappe dedans ne
 * devrait pas obliger à recréer le texte. Une fois publié, il est figé — la
 * règle est tenue en base, cette action ne fait que ne pas proposer le champ.
 *
 * UN REFUS RÉPOND, IL NE REDIRIGE PLUS : les valeurs tapées reviennent dans la
 * réponse de l'action (voir lib/form-state.ts).
 */

const LIST = '/admin/textes';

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

/** Ce qui repart vers le formulaire après un refus. Aucun secret ici. */
function typedValues(formData: FormData, parsed: Parsed): Record<string, string> {
  const values: Record<string, string> = { heading: parsed.heading, body: parsed.body };

  for (const name of [
    'slug',
    'subject_code',
    'level_code',
    'theme_slug',
    'media_id',
    'publish_at',
  ]) {
    const value = formData.get(name);
    if (value !== null) values[name] = String(value);
  }

  return values;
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

export async function createTextAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const parsed = parse(formData);
  const slug = String(formData.get('slug') ?? '').trim();
  const subjectCode = String(formData.get('subject_code') ?? '');
  const levelCode = String(formData.get('level_code') ?? '');
  const themeSlug = String(formData.get('theme_slug') ?? '');

  const { client, userId } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  if (!SLUG.test(slug)) return no('admin.error.slug');
  if (parsed.heading.length === 0 || parsed.body.length === 0) {
    return no('admin.error.frRequired');
  }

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

  if (error || !data) return no(dbErrorKey(error));

  redirect(`${LIST}/${data.id}?ok=admin.created`);
}

export async function updateTextAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = String(formData.get('id') ?? '');
  const parsed = parse(formData);
  const themeSlug = String(formData.get('theme_slug') ?? '');
  // Champ absent du formulaire anglais : `null` effacerait l'image, alors
  // qu'on voulait seulement traduire un titre. On ne touche donc à
  // `media_id` que quand le champ est présent.
  const hasMedia = formData.has('media_id');
  const mediaId = String(formData.get('media_id') ?? '');

  const { client, state } = await requireStaff();
  const { t } = await getPage(client);
  const values = typedValues(formData, parsed);
  const no = (key: string): FormState => refused(previous, t(key), values);

  const schedule = publishAtPatch(formData, state.timezone);
  if (schedule === 'invalid') return no('admin.error.publishAt');

  const { data: current } = await client
    .from('texts')
    .select('title, body, status')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  // Vider le français rendrait le texte illisible pour tout le monde, y
  // compris pour un enfant qui lit en anglais : c'est la langue de repli.
  if (parsed.lang === 'fr' && (parsed.heading.length === 0 || parsed.body.length === 0)) {
    return no('admin.error.frRequired');
  }

  /*
    LE RANGEMENT ET L'ADRESSE SE CORRIGENT, en français seulement : une
    traduction traduit des phrases, elle ne range pas un texte.

    Le slug n'est accepté QUE sur un brouillon. L'écran ne propose pas le champ
    autrement, mais un formulaire forgé le pourrait : on relit donc le statut
    en base plutôt que de croire ce qui arrive.
  */
  const filing: { slug?: string; subject_code?: string; level_code?: string } = {};

  if (parsed.lang === 'fr') {
    const subjectCode = String(formData.get('subject_code') ?? '');
    const levelCode = String(formData.get('level_code') ?? '');
    if (subjectCode.length > 0) filing.subject_code = subjectCode;
    if (levelCode.length > 0) filing.level_code = levelCode;

    if (formData.has('slug') && current.status === 'draft') {
      const slug = String(formData.get('slug') ?? '').trim();
      if (!SLUG.test(slug)) return no('admin.error.slug');
      filing.slug = slug;
    }
  }

  const refusal = writeErrorKey(
    await client
      .from('texts')
      .update({
        title: merge(current.title, parsed.lang, parsed.heading),
        body: merge(current.body, parsed.lang, parsed.body),
        ...filing,
        ...(schedule ?? {}),
        ...(themeSlug.length > 0 ? { theme_slug: themeSlug } : {}),
        ...(hasMedia ? { media_id: mediaId.length > 0 ? mediaId : null } : {}),
      })
      .eq('id', id)
      .select('id'),
  );
  if (refusal) return no(refusal);

  redirect(`${LIST}/${id}?lang=${parsed.lang}&ok=admin.saved`);
}
