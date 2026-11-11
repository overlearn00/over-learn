import type { Database, SupabaseClient } from '@over-learn/db';
import { applyTypography, DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';

/**
 * LECTURE DU CONTENU PÉDAGOGIQUE.
 *
 * Chaque lecture destinée à un enfant pose EXPLICITEMENT la porte de
 * publication, et ce n'est pas une ceinture de plus par-dessus les bretelles de
 * la RLS. La recette du 11 novembre 2026 a montré pourquoi : la politique
 * `exercises_write_staff` couvre aussi le SELECT, donc un compte de l'équipe
 * qui ouvre le mode enfant voit les BROUILLONS. La série lui proposait cinq
 * questions quand un enfant ordinaire n'en voyait que quatre, et la cinquième
 * menait à une impasse. Le contenu montré à un enfant ne dépend pas du rôle de
 * qui tient l'appareil : il est publié, ou il n'est pas là.
 *
 * La RLS reste la barrière — elle, un client ne peut pas la contourner. Ce
 * filtre-ci dit la règle de PRODUIT, qui est plus étroite que la règle de
 * sécurité.
 *
 * Les champs traduisibles suivent la cascade du projet : langue demandée,
 * repli français, et jamais la clé brute à l'écran.
 */

/**
 * La fenêtre de publication, en syntaxe PostgREST.
 *
 * `now` n'est PAS une horloge de navigateur ni de serveur web : la chaîne part
 * telle quelle et c'est Postgres qui la transforme en instant, exactement comme
 * dans les politiques RLS (`publish_at is null or publish_at <= now()`). Une
 * date calculée côté Next.js aurait fait dépendre la visibilité d'un contenu de
 * l'horloge de la machine qui rend la page.
 *
 * `now()` et non `app_now()` : le décalage d'un compte de test sert à simuler
 * des JOURS pour les séries et les badges, pas à sortir un contenu avant
 * l'heure décidée par Aïda.
 */
export const PUBLISH_WINDOW = 'publish_at.is.null,publish_at.lte.now';

/** Statut exigé de tout contenu montré à un enfant. */
export const PUBLISHED = 'published';

function pick(value: unknown, locale: Locale, fallback = ''): string {
  const byLang = value as Record<string, string> | null;
  const text = byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? fallback;
  // La typographie française est posée À L'AFFICHAGE, jamais en base : le texte
  // d'Aïda garde ses espaces ordinaires, et l'écran montre des fines
  // insécables. Même fonction que pour `ui_strings`.
  return applyTypography(text, locale);
}

export interface Subject {
  code: string;
  label: string;
  /**
   * Libellé court, pour les boutons étroits (« Maths »).
   *
   * Repli sur le libellé complet : une matière sans libellé court s'affiche
   * entière, et rien ne casse. C'est la colonne `subjects.short_label`, donc
   * une donnée qu'Aïda règle depuis l'administration — pas une abréviation
   * inventée par l'écran.
   */
  shortLabel: string;
}

export async function getActiveSubjects(
  client: SupabaseClient,
  locale: Locale,
): Promise<Subject[]> {
  const { data } = await client
    .from('subjects')
    .select('code, label, short_label')
    .eq('is_active', true)
    .order('sort_order');

  return (data ?? []).map((row) => {
    const label = pick(row.label, locale, row.code);
    return { code: row.code, label, shortLabel: pick(row.short_label, locale, label) };
  });
}

export interface Theme {
  slug: string;
  label: string;
}

export async function getThemes(client: SupabaseClient, locale: Locale): Promise<Theme[]> {
  const { data } = await client.from('themes').select('slug, label').order('sort_order');

  return (data ?? []).map((row) => ({ slug: row.slug, label: pick(row.label, locale, row.slug) }));
}

export interface TextSummary {
  id: string;
  slug: string;
  title: string;
  themeSlug: string;
  subjectCode: string;
}

export async function listTexts(
  client: SupabaseClient,
  locale: Locale,
  filters: { levelCode: string; themeSlug?: string },
): Promise<TextSummary[]> {
  let query = client
    .from('texts')
    .select('id, slug, title, theme_slug, subject_code')
    .eq('status', PUBLISHED)
    .or(PUBLISH_WINDOW)
    .eq('level_code', filters.levelCode)
    .order('slug');

  if (filters.themeSlug) query = query.eq('theme_slug', filters.themeSlug);

  const { data } = await query;

  return (data ?? []).map((row) => ({
    id: row.id,
    slug: row.slug,
    title: pick(row.title, locale, row.slug),
    themeSlug: row.theme_slug,
    subjectCode: row.subject_code,
  }));
}

export interface TextDetail extends TextSummary {
  body: string;
  levelCode: string;
  /** Image d'illustration : son chemin dans le seau, et son texte de remplacement. */
  mediaPath: string | null;
  mediaAlt: string;
}

export async function getText(
  client: SupabaseClient,
  locale: Locale,
  slug: string,
): Promise<TextDetail | null> {
  const { data } = await client
    .from('texts')
    .select('id, slug, title, body, theme_slug, subject_code, level_code, media(path, alt)')
    .eq('status', PUBLISHED)
    .or(PUBLISH_WINDOW)
    .eq('slug', slug)
    .maybeSingle();

  if (!data) return null;

  // La jointure ne rend l'image que si sa fiche est publiée : la politique
  // `media_read_published` s'applique à la jointure comme au reste. Un texte
  // publié dont l'image est en brouillon s'affiche donc sans image, et non
  // avec une image cassée.
  const media = data.media as { path: string; alt: unknown } | null;

  return {
    id: data.id,
    slug: data.slug,
    title: pick(data.title, locale, data.slug),
    body: pick(data.body, locale),
    themeSlug: data.theme_slug,
    subjectCode: data.subject_code,
    levelCode: data.level_code,
    mediaPath: media?.path ?? null,
    mediaAlt: media ? pick(media.alt, locale) : '',
  };
}

export interface ExerciseChoice {
  id: string;
  label: string;
}

/** Type d'exercice, repris du schéma : la liste vit en base, pas ici. */
export type ExerciseType = Database['public']['Enums']['exercise_type'];

export interface Exercise {
  id: string;
  type: ExerciseType;
  subjectCode: string;
  prompt: string;
  explanation: string;
  choices: ExerciseChoice[];
  /**
   * Le texte source, quand la question en a un.
   *
   * Pourquoi c'est ici : une question de compréhension rattachée à un texte
   * peut arriver dans une série qui n'est PAS rattachée à ce texte — c'est le
   * cas de l'exercice du jour, ouvert sur une matière. L'élève lisait alors
   * « Pourquoi Lina hésite-t-elle au rayon fruits ? » sans avoir le passage
   * sous les yeux. L'écran a besoin de l'adresse du texte pour proposer de le
   * relire ; il ne peut pas la deviner depuis la série.
   */
  textId: string | null;
  textSlug: string | null;
}

interface RawExerciseContent {
  prompt?: string;
  explanation?: string;
  choices?: { id: string; label: string }[];
}

/**
 * Le contenu d'un exercice est un objet par langue, validé en base par un
 * schéma JSON versionné. Ici on choisit la langue, sans jamais rendre un
 * exercice à moitié traduit : si la langue demandée manque, tout vient du
 * français, choix et consigne ensemble. Mélanger les deux donnerait une
 * consigne anglaise avec des réponses françaises.
 */
function localizeExercise(
  row: {
    id: string;
    type: ExerciseType;
    subject_code: string;
    content: unknown;
    text_id?: string | null;
    texts?: { slug: string } | null;
  },
  locale: Locale,
): Exercise | null {
  const byLang = row.content as Record<string, RawExerciseContent> | null;
  const content = byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE];
  if (!content?.prompt || !content.choices?.length) return null;

  // Même règle que `pick` : la typographie française est posée à l'affichage.
  // La consigne d'un exercice de compréhension finit presque toujours par un
  // point d'interrogation — c'est le cas le plus visible de tout le produit.
  const typo = (value: string): string => applyTypography(value, locale);

  return {
    id: row.id,
    type: row.type,
    subjectCode: row.subject_code,
    prompt: typo(content.prompt),
    explanation: typo(content.explanation ?? ''),
    choices: content.choices.map((choice) => ({ id: choice.id, label: typo(choice.label) })),
    textId: row.text_id ?? null,
    // La jointure ne rend le texte que s'il est publié : la RLS s'y applique
    // comme ailleurs. Un texte en brouillon laisse donc `null`, et l'écran ne
    // propose pas de relire une page qui n'existe pas encore.
    textSlug: row.texts?.slug ?? null,
  };
}

export async function listExercises(
  client: SupabaseClient,
  locale: Locale,
  filters: { levelCode: string; subjectCode?: string; textId?: string; types?: ExerciseType[] },
): Promise<Exercise[]> {
  let query = client
    .from('exercises')
    .select('id, type, subject_code, content, text_id, texts(slug)')
    .eq('status', PUBLISHED)
    .or(PUBLISH_WINDOW)
    .eq('level_code', filters.levelCode)
    .order('created_at');

  if (filters.subjectCode) query = query.eq('subject_code', filters.subjectCode);
  if (filters.textId) query = query.eq('text_id', filters.textId);
  if (filters.types?.length) query = query.in('type', filters.types);

  const { data } = await query;

  return (data ?? [])
    .map((row) => localizeExercise(row, locale))
    .filter((exercise): exercise is Exercise => exercise !== null);
}

export async function getExercise(
  client: SupabaseClient,
  locale: Locale,
  id: string,
): Promise<Exercise | null> {
  const { data } = await client
    .from('exercises')
    .select('id, type, subject_code, content, text_id, texts(slug)')
    .eq('status', PUBLISHED)
    .or(PUBLISH_WINDOW)
    .eq('id', id)
    .maybeSingle();

  return data ? localizeExercise(data, locale) : null;
}
