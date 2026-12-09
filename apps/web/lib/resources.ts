import type { SupabaseClient } from '@over-learn/db';
import { applyTypography, DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';
import type { AvatarChoice } from '@/components/avatar';

/**
 * RESSOURCES DE LECTURE : textes et leçons, vus comme une seule chose.
 *
 * L'onglet « Cours » ne distingue pas les deux, la carte « Reprendre une
 * ressource » non plus, et l'écran de lecture est le même. Ce fichier ne fait
 * donc que LIRE ce que la base calcule déjà : `child_library`, `resume_reading`,
 * `resource_detail`, `daily_exercise`, `child_streak`.
 *
 * CE FICHIER N'IMPORTE PLUS `PUBLISH_WINDOW` NI `PUBLISHED` (lot H), et c'est
 * la preuve la plus courte que la fenêtre de publication a quitté le
 * TypeScript : il ne reste plus un seul endroit, ici, où elle pourrait
 * diverger de la base. `lib/content.ts` les garde pour l'ADMINISTRATION, qui
 * lit les brouillons et les tris d'Aïda — un autre besoin, un autre public.
 *
 * Aucune règle ici. Le niveau de l'enfant, le filtrage du publié, le découpage
 * en pages et l'avancement vivent en base, parce qu'iOS et Android liront les
 * mêmes fonctions.
 */

export type ResourceType = 'text' | 'lesson';

function pick(value: unknown, locale: Locale, fallback = ''): string {
  const byLang = value as Record<string, string> | null;
  const text = byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? fallback;
  // La typographie française est posée À L'AFFICHAGE, jamais en base : le texte
  // d'Aïda garde ses espaces ordinaires, et l'écran montre des fines
  // insécables. Même fonction que pour `ui_strings`.
  return applyTypography(text, locale);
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

/*
  `getResourcePages` A DISPARU AVEC LE LOT H, et son absence se raconte.

  Elle appelait `resource_pages` pour obtenir les pages seules. Depuis que
  `resource_detail` rend la fiche ET les pages en un appel, l'écran de lecture
  n'a plus besoin des deux, et aucun autre écran ne lisait des pages sans leur
  fiche. La laisser exportée aurait donné une seconde porte vers la même chose,
  qu'on aurait fini par employer pour « ne lire que les pages » — c'est-à-dire
  en refaisant la fenêtre de publication quelque part.

  La fonction SQL `resource_pages`, elle, reste : iOS et Android l'appellent
  encore, et c'est `resource_detail` qui s'en sert pour découper.
*/

/**
 * Les pages rendues par la base, composées pour l'écran.
 *
 * La typographie française est posée ICI, sur la prose la plus lue du produit :
 * c'est sur une page de lecture qu'un guillemet fermant seul en début de ligne
 * se voit le plus, et c'est là qu'un lecteur dys trébuche. Écrite une fois,
 * parce que deux portes mènent aux mêmes pages — la fiche complète
 * (`resource_detail`) et les pages seules (`resource_pages`).
 */
function composePages(
  pages: { heading?: string | null; body?: string; kind?: string | null }[],
  locale: Locale,
): ResourcePage[] {
  return pages.map((page) => ({
    heading:
      page.heading === null || page.heading === undefined
        ? null
        : applyTypography(page.heading, locale),
    body: applyTypography(page.body ?? '', locale),
    kind: page.kind ?? null,
  }));
}

export interface DailyExercise {
  available: boolean;
  /**
   * Une série d'entraînement a déjà été TERMINÉE aujourd'hui.
   *
   * « Aujourd'hui » est le jour de la famille, pris sur l'heure applicative :
   * c'est la base qui le dit (`daily_exercise`), parce que le calculer ici
   * donnerait le jour du serveur — UTC en production — et qu'il faudrait
   * l'écrire une deuxième fois pour iOS.
   */
  doneToday: boolean;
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
    done_today?: boolean;
    subject_code?: string;
    item_count?: number;
    minutes?: number;
  };

  const doneToday = raw.done_today === true;

  if (!raw.available) return { available: false, doneToday };

  return {
    available: true,
    doneToday,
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
  /**
   * Le message de la bulle, CHOISI EN BASE par `avatar_message_today` : le
   * dernier message sans réponse posé le jour de la famille, sinon un message
   * neutre. Toujours présent — une bulle vide n'existe pas.
   */
  message: { key: string; params: Record<string, string> };
}

export async function getAvatarState(
  client: SupabaseClient,
  childId: string,
): Promise<AvatarState> {
  const [{ data: items }, { data: childRow }, { data: message }] = await Promise.all([
    client.from('avatar_items').select('key, shape_key'),
    client.from('children').select('avatar').eq('id', childId).maybeSingle(),
    // Le CHOIX du message est en base, pas ici : « le jour de la famille » est
    // pris dans son fuseau et sur l'heure applicative, et iOS comme Android
    // liront la même fonction. Cet écran ne filtre plus rien par date.
    client.rpc('avatar_message_today', { p_child_id: childId }),
  ]);

  const chosen = message as { key?: string; params?: Record<string, string> } | null;

  return {
    choice: (childRow?.avatar ?? {}) as AvatarChoice,
    shapes: Object.fromEntries((items ?? []).map((item) => [item.key, item.shape_key])),
    // Repli sur le message neutre si la fonction n'a pas répondu : une bulle
    // vide ne doit jamais apparaître, même en cas d'erreur.
    message: {
      key: chosen?.key ?? 'avatar.message.neutral',
      params: chosen?.params ?? {},
    },
  };
}

// --------------------------------------------------------------- les chiffres
export interface ChildMetrics {
  /** Questions commencées, DISTINCTES : jamais le nombre d'essais. */
  exercisesAttempted: number;
  solved: number;
  solvedFirstTry: number;
  solvedWithoutHints: number;
  hintsUsed: number;
  minutesSpent: number;
  bySubject: Record<string, { attempted: number; solved: number }>;
}

/**
 * LES CHIFFRES D'UN ENFANT — une seule source, et elle est en base.
 *
 * Défaut relevé à la revue de la phase D : l'écran de fin de série comptait les
 * bonnes réponses EN TYPESCRIPT, à partir de la liste des exercices, et la page
 * de progression lisait `child_progress`, qui comptait des lignes de
 * `attempts`. Pour la même série, l'un disait « 2 sur 2 » et l'autre
 * « 3 questions répondues ». Les deux avaient raison de leur point de vue, et
 * c'est bien le problème : deux arithmétiques pour une même réalité.
 *
 * `child_metrics` compte par QUESTION, en SQL, et c'est tout ce qui reste à
 * faire ici : lire, et renommer en camelCase. Aucun calcul — un calcul écrit
 * dans cette fonction ne s'appliquerait qu'au web, et iOS et Android liraient
 * autre chose.
 *
 * `sessionId` restreint à une série : c'est ce dont l'écran de fin a besoin,
 * avec exactement la même arithmétique que la progression.
 */
export async function getChildMetrics(
  client: SupabaseClient,
  childId: string,
  sessionId?: string,
): Promise<ChildMetrics> {
  const { data } = await client.rpc('child_metrics', {
    p_child_id: childId,
    ...(sessionId ? { p_session_id: sessionId } : {}),
  });

  const raw = (data ?? {}) as {
    exercises_attempted?: number;
    solved?: number;
    solved_first_try?: number;
    solved_without_hints?: number;
    hints_used?: number;
    minutes_spent?: number;
    by_subject?: Record<string, { attempted?: number; solved?: number }>;
  };

  return {
    exercisesAttempted: raw.exercises_attempted ?? 0,
    solved: raw.solved ?? 0,
    solvedFirstTry: raw.solved_first_try ?? 0,
    solvedWithoutHints: raw.solved_without_hints ?? 0,
    hintsUsed: raw.hints_used ?? 0,
    minutesSpent: raw.minutes_spent ?? 0,
    bySubject: Object.fromEntries(
      Object.entries(raw.by_subject ?? {}).map(([code, row]) => [
        code,
        { attempted: row.attempted ?? 0, solved: row.solved ?? 0 },
      ]),
    ),
  };
}

/**
 * La date de la dernière série commencée par un enfant, ou `null`.
 *
 * Une lecture, pas un calcul : `attempt_sessions` est lisible par le parent
 * (RLS : ses enfants seulement), et la plus récente est une simple requête
 * triée. Le détail des réponses, lui, reste fermé — on ne lit ici qu'une date.
 */
export async function getLastActivity(
  client: SupabaseClient,
  childId: string,
): Promise<string | null> {
  const { data } = await client
    .from('attempt_sessions')
    .select('started_at')
    .eq('child_id', childId)
    .order('started_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  return data?.started_at ?? null;
}

// ------------------------------------------------------------------- badges
export interface ChildBadge {
  code: string;
  label: string;
  description: string;
  iconName: string;
  earned: boolean;
  awardedAt: string | null;
}

/**
 * LES BADGES DE L'ENFANT, GAGNÉS D'ABORD.
 *
 * Une seule fonction pour l'accueil, la galerie et l'éditeur d'avatar : le
 * même badge doit porter le même nom et la même icône aux trois endroits.
 *
 * L'ORDRE EST UNE DÉCISION DE PRODUIT, pas un hasard de table. Avant la revue
 * de la phase D, la carte de l'accueil annonçait « À gagner » alors que
 * « Premier pas » venait d'être gagné : l'enfant lisait l'inverse de ce qui
 * s'était passé. Les badges gagnés passent donc devant, du plus récent au plus
 * ancien ; les autres suivent dans l'ordre d'affichage voulu par Aïda
 * (`sort_order`), parce que ce sont des objectifs et qu'un objectif se présente
 * dans l'ordre où on l'atteint.
 *
 * `badges` est lisible par un client (publié seulement, RLS), `student_badges`
 * ne rend que les badges des enfants du compte : deux lectures, aucune règle.
 */
export async function listChildBadges(
  client: SupabaseClient,
  locale: Locale,
  childId: string,
): Promise<ChildBadge[]> {
  const [{ data: badges }, { data: earned }] = await Promise.all([
    client.from('badges').select('code, label, description, icon_name').order('sort_order'),
    client.from('student_badges').select('badge_code, awarded_at').eq('child_id', childId),
  ]);

  const awardedAt = new Map((earned ?? []).map((row) => [row.badge_code, row.awarded_at]));

  const all = (badges ?? []).map((row, order) => ({
    code: row.code,
    label: pick(row.label, locale, row.code),
    description: pick(row.description, locale),
    iconName: row.icon_name,
    earned: awardedAt.has(row.code),
    awardedAt: awardedAt.get(row.code) ?? null,
    order,
  }));

  return all
    .sort((left, right) => {
      if (left.earned !== right.earned) return left.earned ? -1 : 1;
      if (left.earned && right.earned) {
        return (right.awardedAt ?? '').localeCompare(left.awardedAt ?? '');
      }
      return left.order - right.order;
    })
    .map(({ order: _order, ...badge }) => badge);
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
 * Une ressource par son type et son adresse, AVEC SES PAGES, en un seul appel.
 *
 * LA JOINTURE EST DESCENDUE EN BASE (lot H). Cette fonction lisait `texts` et
 * `lessons` directement et posait elle-même, en TypeScript, deux règles de
 * produit : la fenêtre de publication, et la jointure `media` qui ne rend
 * l'image que si SA fiche est publiée. Trois clients, trois copies à tenir —
 * et c'est pour ne pas en écrire une troisième que l'onglet « Cours » d'Android
 * a été livré sans illustration.
 *
 * `resource_detail` rend maintenant les deux, plus les pages : un seul appel
 * pour un écran, et la même réponse pour le web, iOS et Android.
 *
 * Ce qui reste ICI, et c'est de la plomberie, pas une règle : la cascade de
 * langue sur les champs traduisibles, et la typographie française appliquée
 * aux pages — la base rend le texte, l'écran le compose.
 */
export async function getResourceBySlug(
  client: SupabaseClient,
  locale: Locale,
  type: ResourceType,
  slug: string,
): Promise<(ResourceDetail & { pages: ResourcePage[] }) | null> {
  const { data } = await client.rpc('resource_detail', {
    p_resource_type: type,
    p_slug: slug,
    p_lang: locale,
  });

  if (!data) return null;

  const row = data as {
    resource_id: string;
    slug: string;
    title: unknown;
    subject_code: string;
    level_code: string;
    media_path: string | null;
    media_alt: unknown;
    pages: { heading?: string | null; body?: string; kind?: string | null }[] | null;
  };

  return {
    type,
    id: row.resource_id,
    slug: row.slug,
    title: pick(row.title, locale, row.slug),
    subjectCode: row.subject_code,
    levelCode: row.level_code,
    mediaPath: row.media_path,
    // Pas d'image, pas de texte de remplacement : la base rend `null` dans les
    // deux cas qui se ressemblent — aucune illustration, ou une illustration
    // dont la fiche n'est pas publiée — et l'écran n'affiche rien plutôt
    // qu'une image cassée.
    mediaAlt: row.media_alt ? pick(row.media_alt, locale) : '',
    pages: composePages(row.pages ?? [], locale),
  };
}

/**
 * CE QUI A RÉSISTÉ.
 *
 * Les chiffres de `child_metrics` comptent le MEILLEUR résultat par question,
 * et c'est le bon choix pour un enfant — on ne lui reproche pas éternellement
 * une erreur qu'il a corrigée. Mais ils ne peuvent alors jamais montrer ce qui
 * a coincé, ce que le site public promet pourtant au parent (recette du
 * 11 novembre 2026, n° 13).
 *
 * Cette liste répond à une autre question, et ne change aucun nombre. La règle
 * — « pas trouvée du premier coup dans la première série où elle a été
 * posée » — est celle de `solved_first_try`, écrite une seule fois, en base.
 */
export interface ReviewItem {
  exerciseId: string;
  subjectCode: string;
  prompt: string;
  lastSeenAt: string;
}

export async function getToReview(
  client: SupabaseClient,
  locale: Locale,
  childId: string,
  limit = 10,
): Promise<ReviewItem[]> {
  const { data } = await client.rpc('child_to_review', {
    p_child_id: childId,
    p_limit: limit,
  });

  const rows = (data ?? []) as {
    exercise_id: string;
    subject_code: string;
    prompt: string | null;
    last_seen_at: string;
  }[];

  return rows.map((row) => ({
    exerciseId: row.exercise_id,
    subjectCode: row.subject_code,
    // Même règle d'affichage que partout : la typographie française est posée
    // à l'écran, jamais en base.
    prompt: applyTypography(row.prompt ?? '', locale),
    lastSeenAt: row.last_seen_at,
  }));
}
