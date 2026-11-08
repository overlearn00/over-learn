import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';
import type { AvatarChoice } from '@/components/avatar';

/**
 * RESSOURCES DE LECTURE : textes et leçons, vus comme une seule chose.
 *
 * L'onglet « Cours » ne distingue pas les deux, la carte « Reprendre une
 * ressource » non plus, et l'écran de lecture est le même. Ce fichier ne fait
 * donc que LIRE ce que la base calcule déjà : `child_library`, `resume_reading`,
 * `resource_pages`, `daily_exercise`, `child_streak`.
 *
 * Aucune règle ici. Le niveau de l'enfant, le filtrage du publié, le découpage
 * en pages et l'avancement vivent en base, parce qu'iOS et Android liront les
 * mêmes fonctions.
 */

export type ResourceType = 'text' | 'lesson';

function pick(value: unknown, locale: Locale, fallback = ''): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? fallback;
}

export interface LibraryEntry {
  type: ResourceType;
  id: string;
  slug: string;
  title: string;
  summary: string;
  subjectCode: string;
  pagesTotal: number;
  lastPage: number;
  pagesRead: number;
  completed: boolean;
}

export async function getChildLibrary(
  client: SupabaseClient,
  locale: Locale,
  childId: string,
  filters: { subjectCode?: string; type?: ResourceType } = {},
): Promise<LibraryEntry[]> {
  const { data } = await client.rpc('child_library', {
    p_child_id: childId,
    ...(filters.subjectCode ? { p_subject_code: filters.subjectCode } : {}),
    ...(filters.type ? { p_resource_type: filters.type } : {}),
  });

  return (data ?? []).map((row) => ({
    type: row.resource_type as ResourceType,
    id: row.resource_id,
    slug: row.slug,
    title: pick(row.title, locale, row.slug),
    summary: pick(row.summary, locale),
    subjectCode: row.subject_code,
    pagesTotal: row.pages_total,
    lastPage: row.last_page,
    pagesRead: row.pages_read,
    completed: row.completed,
  }));
}

export interface ResumeEntry {
  type: ResourceType;
  id: string;
  slug: string;
  title: string;
  subjectCode: string;
  pagesTotal: number;
  lastPage: number;
  pagesRead: number;
}

export async function getResumeReading(
  client: SupabaseClient,
  locale: Locale,
  childId: string,
): Promise<ResumeEntry[]> {
  const { data } = await client.rpc('resume_reading', { p_child_id: childId });

  return (data ?? []).map((row) => ({
    type: row.resource_type as ResourceType,
    id: row.resource_id,
    slug: row.slug,
    title: pick(row.title, locale, row.slug),
    subjectCode: row.subject_code,
    pagesTotal: row.pages_total,
    lastPage: row.last_page,
    pagesRead: row.pages_read,
  }));
}

export interface ResourcePage {
  heading: string | null;
  body: string;
  kind: string | null;
}

export async function getResourcePages(
  client: SupabaseClient,
  locale: Locale,
  type: ResourceType,
  id: string,
): Promise<ResourcePage[]> {
  const { data } = await client.rpc('resource_pages', {
    p_resource_type: type,
    p_resource_id: id,
    p_lang: locale,
  });

  const pages = (data ?? []) as { heading?: string | null; body?: string; kind?: string | null }[];
  return pages.map((page) => ({
    heading: page.heading ?? null,
    body: page.body ?? '',
    kind: page.kind ?? null,
  }));
}

export interface DailyExercise {
  available: boolean;
  subjectCode?: string;
  itemCount?: number;
  minutes?: number;
}

export async function getDailyExercise(
  client: SupabaseClient,
  childId: string,
): Promise<DailyExercise> {
  const { data } = await client.rpc('daily_exercise', { p_child_id: childId });
  const raw = (data ?? {}) as {
    available?: boolean;
    subject_code?: string;
    item_count?: number;
    minutes?: number;
  };

  if (!raw.available) return { available: false };

  return {
    available: true,
    ...(raw.subject_code ? { subjectCode: raw.subject_code } : {}),
    ...(typeof raw.item_count === 'number' ? { itemCount: raw.item_count } : {}),
    ...(typeof raw.minutes === 'number' ? { minutes: raw.minutes } : {}),
  };
}

export async function getChildStreak(client: SupabaseClient, childId: string): Promise<number> {
  const { data } = await client.rpc('child_streak', { p_child_id: childId });
  return typeof data === 'number' ? data : 0;
}

/** Avatar de l'enfant et table des formes : ce qu'il faut pour le dessiner. */
export interface AvatarState {
  choice: AvatarChoice;
  shapes: Record<string, string>;
  /** Dernier message non répondu, prêt à mettre dans la bulle. */
  message: { key: string; params: Record<string, string> } | null;
}

export async function getAvatarState(
  client: SupabaseClient,
  childId: string,
): Promise<AvatarState> {
  const [{ data: items }, { data: childRow }, { data: messages }] = await Promise.all([
    client.from('avatar_items').select('key, shape_key'),
    client.from('children').select('avatar').eq('id', childId).maybeSingle(),
    client
      .from('avatar_messages')
      .select('message_key, params')
      .eq('child_id', childId)
      .is('reply_choice', null)
      .order('shown_at', { ascending: false })
      .limit(1),
  ]);

  const latest = messages?.[0];

  return {
    choice: (childRow?.avatar ?? {}) as AvatarChoice,
    shapes: Object.fromEntries((items ?? []).map((item) => [item.key, item.shape_key])),
    message: latest
      ? {
          key: latest.message_key,
          params: (latest.params ?? {}) as Record<string, string>,
        }
      : null,
  };
}

/**
 * SEGMENT D'ADRESSE DE CHAQUE TYPE DE RESSOURCE.
 *
 * En français dans l'URL, parce que toutes les adresses du produit le sont
 * (`/enfant/lire`, `/espace-parent`). La correspondance vit ici, une fois :
 * ailleurs on ne manipule que `ResourceType`.
 */
export const RESOURCE_SEGMENT: Record<ResourceType, string> = {
  text: 'texte',
  lesson: 'lecon',
};

export function resourceTypeOfSegment(segment: string): ResourceType | null {
  if (segment === RESOURCE_SEGMENT.text) return 'text';
  if (segment === RESOURCE_SEGMENT.lesson) return 'lesson';
  return null;
}

export function resourceHref(type: ResourceType, slug: string, page?: number): string {
  const base = `/enfant/lire/${RESOURCE_SEGMENT[type]}/${slug}`;
  return page && page > 1 ? `${base}?page=${page}` : base;
}

export interface ResourceDetail {
  type: ResourceType;
  id: string;
  slug: string;
  title: string;
  subjectCode: string;
  levelCode: string;
  /** Image d'illustration : son chemin dans le seau, et son texte de remplacement. */
  mediaPath: string | null;
  mediaAlt: string;
}

/**
 * Une ressource par son type et son identifiant d'adresse.
 *
 * Aucun filtre sur `status` ici : c'est la RLS qui le pose. Un brouillon ne
 * sort pas de la base, et l'écrire une seconde fois en TypeScript laisserait
 * croire que la protection vient du code.
 *
 * La jointure sur `media` ne rend l'image que si sa fiche est publiée : un
 * texte publié dont l'image est en brouillon s'affiche donc sans image, et non
 * avec une image cassée.
 */
export async function getResourceBySlug(
  client: SupabaseClient,
  locale: Locale,
  type: ResourceType,
  slug: string,
): Promise<ResourceDetail | null> {
  if (type === 'text') {
    const { data } = await client
      .from('texts')
      .select('id, slug, title, subject_code, level_code, media(path, alt)')
      .eq('slug', slug)
      .maybeSingle();

    if (!data) return null;
    const media = data.media as { path: string; alt: unknown } | null;

    return {
      type,
      id: data.id,
      slug: data.slug,
      title: pick(data.title, locale, data.slug),
      subjectCode: data.subject_code,
      levelCode: data.level_code,
      mediaPath: media?.path ?? null,
      mediaAlt: media ? pick(media.alt, locale) : '',
    };
  }

  const { data } = await client
    .from('lessons')
    .select('id, slug, title, subject_code, level_code, media(path, alt)')
    .eq('slug', slug)
    .maybeSingle();

  if (!data) return null;
  const media = data.media as { path: string; alt: unknown } | null;

  return {
    type,
    id: data.id,
    slug: data.slug,
    title: pick(data.title, locale, data.slug),
    subjectCode: data.subject_code,
    levelCode: data.level_code,
    mediaPath: media?.path ?? null,
    mediaAlt: media ? pick(media.alt, locale) : '',
  };
}
