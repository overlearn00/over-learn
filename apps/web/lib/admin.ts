import type { Database, Json, SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';

/**
 * LECTURES DE L'ADMINISTRATION.
 *
 * Différence avec `lib/content.ts` : ici on veut TOUS les statuts, brouillons
 * compris. Aucun filtre n'est écrit pour autant — c'est la politique RLS
 * `*_write_staff` qui, parce qu'elle couvre aussi le SELECT, rend les
 * brouillons à l'équipe et à elle seule. Un parent qui appellerait ces mêmes
 * requêtes ne verrait que le contenu publié.
 *
 * Les libellés traduisibles suivent la cascade du projet : langue demandée,
 * repli français, et jamais la clé brute à l'écran.
 */

export type ContentStatus = Database['public']['Enums']['content_status'];
export type ExerciseType = Database['public']['Enums']['exercise_type'];

export const STATUSES: ContentStatus[] = ['draft', 'review', 'published', 'archived'];
export const EXERCISE_TYPES: ExerciseType[] = ['reformulation', 'comprehension', 'positioning'];

/** Les langues d'édition : le français est obligatoire, le reste est optionnel. */
export const EDIT_LANGS = ['fr', 'en'] as const;
export type EditLang = (typeof EDIT_LANGS)[number];

export function isEditLang(value: unknown): value is EditLang {
  return typeof value === 'string' && (EDIT_LANGS as readonly string[]).includes(value);
}

export function isStatus(value: unknown): value is ContentStatus {
  return typeof value === 'string' && (STATUSES as string[]).includes(value);
}

export function isExerciseType(value: unknown): value is ExerciseType {
  return typeof value === 'string' && (EXERCISE_TYPES as string[]).includes(value);
}

function pick(value: unknown, locale: Locale, fallback = ''): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? fallback;
}

// ------------------------------------------------------------ contenu d'exercice
export interface ExerciseChoice {
  id: string;
  label: string;
}

export interface ExerciseBody {
  prompt: string;
  explanation: string;
  choices: ExerciseChoice[];
}

/** Le plafond du schéma JSON. */
export const MAX_CHOICES = 6;

/**
 * Ce que le formulaire offre d'office : au-delà de quatre, l'enfant lit une
 * liste, pas une question. Un exercice qui en a déjà cinq ou six les montre
 * toutes — un champ absent du formulaire serait une proposition effacée.
 */
const USUAL_CHOICES = 4;

/** Identifiants fixes et positionnels : ils doivent être les mêmes dans toutes les langues. */
export const CHOICE_IDS = ['a', 'b', 'c', 'd', 'e', 'f'] as const;

export function readExerciseBody(content: unknown, lang: EditLang): ExerciseBody | null {
  const byLang = content as Record<string, unknown> | null;
  const body = byLang?.[lang] as
    { prompt?: string; explanation?: string; choices?: ExerciseChoice[] } | undefined;
  if (!body) return null;

  return {
    prompt: body.prompt ?? '',
    explanation: body.explanation ?? '',
    choices: Array.isArray(body.choices) ? body.choices : [],
  };
}

/**
 * Les champs de proposition à montrer, avec ce qu'ils contiennent.
 *
 * Une traduction n'offre que les propositions du français, et chacune se
 * retrouve par son IDENTIFIANT : une proposition de plus, tapée dans une
 * traduction, serait écartée à l'enregistrement sans un mot.
 */
export function choiceFields(content: unknown, lang: EditLang): string[] {
  const reference = readExerciseBody(content, 'fr')?.choices ?? [];

  if (lang !== 'fr') {
    const own = readExerciseBody(content, lang)?.choices ?? [];
    return reference.map(({ id }) => own.find((choice) => choice.id === id)?.label ?? '');
  }

  const shown = Math.min(Math.max(reference.length, USUAL_CHOICES), MAX_CHOICES);
  return Array.from({ length: shown }, (_, index) => reference[index]?.label ?? '');
}

/** Une proposition remplie : le champ d'où elle vient, et ce qu'il contient. */
function filledChoices(labels: string[]): { slot: number; label: string }[] {
  return labels
    .map((label, slot) => ({ slot, label: label.trim() }))
    .filter((choice) => choice.label.length > 0);
}

/**
 * Remplace une langue dans le contenu.
 *
 * LES IDENTIFIANTS SUIVENT LA POSITION APRÈS TASSEMENT : si la proposition 2
 * est vide, la 3 devient `b`. `correctAfterCompaction` compte de la même façon.
 * Quand les deux comptaient différemment, « A, vide, C, D » avec D cochée
 * enregistrait `c`, donc C : une mauvaise réponse donnée pour bonne.
 *
 * LES TRADUCTIONS SUIVENT LEUR PROPOSITION quand le français se tasse. La base
 * exige les mêmes identifiants dans toutes les langues, mais elle ne peut pas
 * voir qu'une traduction est restée sous l'identifiant d'une autre phrase.
 *
 * Une traduction, elle, ne change pas la structure : elle garde les
 * identifiants du français. Entièrement vidée, elle est retirée, et le produit
 * retombe sur le français.
 */
export function writeExerciseBody(
  content: unknown,
  lang: EditLang,
  body: { prompt: string; explanation: string; labels: string[] },
): NonNullable<Json> {
  const existing = (content as Record<string, Json> | null) ?? {};
  const reference = readExerciseBody(content, 'fr')?.choices ?? [];
  const prompt = body.prompt.trim();
  const explanation = body.explanation.trim();

  if (lang !== 'fr') {
    const choices = reference.flatMap((choice, slot) => {
      const label = (body.labels[slot] ?? '').trim();
      return label.length > 0 ? [{ id: choice.id, label }] : [];
    });
    if (prompt.length === 0 && explanation.length === 0 && choices.length === 0) {
      return Object.fromEntries(Object.entries(existing).filter(([code]) => code !== lang));
    }
    return { ...existing, [lang]: { prompt, explanation, choices } };
  }

  const kept = filledChoices(body.labels).map((choice, rank) => ({
    ...choice,
    id: CHOICE_IDS[rank] ?? String(rank),
  }));

  const translations = Object.fromEntries(
    Object.entries(existing)
      .filter(([code]) => code !== 'fr')
      .map(([code, value]) => {
        const translated = (value ?? {}) as Record<string, Json>;
        const old = (translated.choices ?? []) as unknown as ExerciseChoice[];
        const choices = kept.flatMap(({ slot, id }) => {
          const label = old.find((choice) => choice.id === reference[slot]?.id)?.label;
          return label ? [{ id, label }] : [];
        });
        return [code, { ...translated, choices }];
      }),
  );

  return {
    ...translations,
    fr: { prompt, explanation, choices: kept.map(({ id, label }) => ({ id, label })) },
  };
}

/**
 * La bonne réponse, recalculée depuis la POSITION cochée. `null` quand elle
 * désigne un champ vide, ou qu'aucune n'est cochée.
 */
export function correctAfterCompaction(labels: string[], correct: string): string | null {
  const slot = CHOICE_IDS.indexOf(correct as (typeof CHOICE_IDS)[number]);
  const rank = filledChoices(labels).findIndex((choice) => choice.slot === slot);
  return CHOICE_IDS[rank] ?? null;
}

// ------------------------------------------------------------------- exercices
export interface AdminExercise {
  id: string;
  type: ExerciseType;
  subjectCode: string;
  levelCode: string;
  textId: string | null;
  status: ContentStatus;
  schemaVersion: number;
  content: unknown;
  updatedAt: string;
  /** La porte temporelle : publié, mais pas avant cet instant. `null` = tout de suite. */
  publishAt: string | null;
}

export interface ExerciseFilters {
  status?: ContentStatus | undefined;
  subjectCode?: string | undefined;
  levelCode?: string | undefined;
}

export async function listExercises(
  client: SupabaseClient,
  filters: ExerciseFilters,
): Promise<AdminExercise[]> {
  let query = client
    .from('exercises')
    .select(
      'id, type, subject_code, level_code, text_id, status, schema_version, content, updated_at, publish_at',
    )
    .order('updated_at', { ascending: false })
    .limit(200);

  if (filters.status) query = query.eq('status', filters.status);
  if (filters.subjectCode) query = query.eq('subject_code', filters.subjectCode);
  if (filters.levelCode) query = query.eq('level_code', filters.levelCode);

  const { data } = await query;
  return (data ?? []).map(toAdminExercise);
}

function toAdminExercise(row: {
  id: string;
  type: ExerciseType;
  subject_code: string;
  level_code: string;
  text_id: string | null;
  status: ContentStatus;
  schema_version: number;
  content: unknown;
  updated_at: string;
  publish_at: string | null;
}): AdminExercise {
  return {
    id: row.id,
    type: row.type,
    subjectCode: row.subject_code,
    levelCode: row.level_code,
    textId: row.text_id,
    status: row.status,
    schemaVersion: row.schema_version,
    content: row.content,
    updatedAt: row.updated_at,
    publishAt: row.publish_at,
  };
}

export async function getExercise(
  client: SupabaseClient,
  id: string,
): Promise<AdminExercise | null> {
  const { data } = await client
    .from('exercises')
    .select(
      'id, type, subject_code, level_code, text_id, status, schema_version, content, updated_at, publish_at',
    )
    .eq('id', id)
    .maybeSingle();

  return data ? toAdminExercise(data) : null;
}

/**
 * La bonne réponse n'est PAS lisible dans la table : l'audit de la phase 2 a
 * retiré ce privilège de colonne, parce qu'un enfant connecté pouvait la lire
 * avant de répondre. L'équipe éditoriale passe donc par une fonction qui
 * vérifie son rôle.
 */
export async function getExerciseAnswer(
  client: SupabaseClient,
  id: string,
): Promise<string | null> {
  const { data } = await client.rpc('staff_exercise_answer', { p_exercise_id: id });
  return (data as string | null) ?? null;
}

// ---------------------------------------------------------------------- textes
export interface AdminText {
  id: string;
  slug: string;
  subjectCode: string;
  levelCode: string;
  themeSlug: string;
  status: ContentStatus;
  title: unknown;
  body: unknown;
  mediaId: string | null;
  updatedAt: string;
  publishAt: string | null;
}

export async function listAdminTexts(
  client: SupabaseClient,
  filters: ExerciseFilters,
): Promise<AdminText[]> {
  let query = client
    .from('texts')
    .select(
      'id, slug, subject_code, level_code, theme_slug, status, title, body, media_id, updated_at, publish_at',
    )
    .order('updated_at', { ascending: false })
    .limit(200);

  if (filters.status) query = query.eq('status', filters.status);
  if (filters.subjectCode) query = query.eq('subject_code', filters.subjectCode);
  if (filters.levelCode) query = query.eq('level_code', filters.levelCode);

  const { data } = await query;
  return (data ?? []).map(toAdminText);
}

function toAdminText(row: {
  id: string;
  slug: string;
  subject_code: string;
  level_code: string;
  theme_slug: string;
  status: ContentStatus;
  title: unknown;
  body: unknown;
  media_id: string | null;
  updated_at: string;
  publish_at: string | null;
}): AdminText {
  return {
    id: row.id,
    slug: row.slug,
    subjectCode: row.subject_code,
    levelCode: row.level_code,
    themeSlug: row.theme_slug,
    status: row.status,
    title: row.title,
    body: row.body,
    mediaId: row.media_id,
    updatedAt: row.updated_at,
    publishAt: row.publish_at,
  };
}

export async function getAdminText(client: SupabaseClient, id: string): Promise<AdminText | null> {
  const { data } = await client
    .from('texts')
    .select(
      'id, slug, subject_code, level_code, theme_slug, status, title, body, media_id, updated_at, publish_at',
    )
    .eq('id', id)
    .maybeSingle();

  return data ? toAdminText(data) : null;
}

/** Titre d'un texte dans la langue d'affichage : pour les listes et les liens. */
export function textTitle(text: AdminText, locale: Locale): string {
  return pick(text.title, locale, text.slug);
}

// ---------------------------------------------------------------------- thèmes
export interface AdminTheme {
  slug: string;
  label: unknown;
  description: unknown;
  sortOrder: number;
  isActive: boolean;
  status: ContentStatus;
}

export async function listAdminThemes(client: SupabaseClient): Promise<AdminTheme[]> {
  const { data } = await client
    .from('themes')
    .select('slug, label, description, sort_order, is_active, status')
    .order('sort_order');

  return (data ?? []).map((row) => ({
    slug: row.slug,
    label: row.label,
    description: row.description,
    sortOrder: row.sort_order,
    isActive: row.is_active,
    status: row.status,
  }));
}

export function themeLabel(theme: AdminTheme, locale: Locale): string {
  return pick(theme.label, locale, theme.slug);
}

// ------------------------------------------------------------------ historique
export interface Revision {
  id: string;
  revision: number;
  changedAt: string;
  changedBy: string | null;
  /** La ligne telle qu'elle était AVANT la modification. */
  snapshot: unknown;
}

/**
 * CE QU'ON VERRA SI ON RESTAURE.
 *
 * Défaut relevé à la recette du 11 novembre 2026 (n° 12) : l'historique
 * n'affichait qu'un numéro de révision et une date. « Révision 3 » ne dit rien
 * de ce qu'on va remettre en place, et le bouton écrase le travail d'après.
 * On choisissait à l'aveugle, puis on vérifiait — ou pas.
 *
 * L'aperçu est COURT et volontairement : c'est un repère pour reconnaître une
 * version, pas une lecture. Le titre d'abord, puis le début du corps.
 */
export function revisionPreview(snapshot: unknown, locale: Locale): string {
  const row = snapshot as Record<string, unknown> | null;
  if (!row) return '';

  const title = pick(row.title, locale, typeof row.slug === 'string' ? row.slug : '');

  // Un exercice n'a pas de titre : sa consigne en tient lieu.
  const body =
    readExerciseBody(row.content, 'fr')?.prompt ??
    readLessonBody(row.content, 'fr')?.summary ??
    pick(row.body, locale);

  const line = [title, body].filter((part) => part.length > 0).join(' — ');
  return line.length > 160 ? `${line.slice(0, 159)}…` : line;
}

export async function listRevisions(
  client: SupabaseClient,
  entityType: 'text' | 'exercise' | 'lesson',
  entityId: string,
): Promise<Revision[]> {
  const { data } = await client
    .from('content_revisions')
    .select('id, revision, changed_at, changed_by, snapshot')
    .eq('entity_type', entityType)
    .eq('entity_id', entityId)
    .order('revision', { ascending: false })
    .limit(100);

  return (data ?? []).map((row) => ({
    id: row.id,
    revision: row.revision,
    changedAt: row.changed_at,
    changedBy: row.changed_by,
    snapshot: row.snapshot,
  }));
}

// --------------------------------------------------------- contrôle de publication
/**
 * La raison qui empêche de publier, ou `null`. Calculée par la BASE : c'est la
 * même fonction que celle appelée par la garde de statut, donc l'écran ne peut
 * pas annoncer « publiable » sur un élément que l'écriture refusera.
 */
export async function publishBlocker(
  client: SupabaseClient,
  entity: 'exercise' | 'text' | 'lesson' | 'theme' | 'badge' | 'avatar_item' | 'media',
  id: string,
): Promise<string | null> {
  const { data } = await client.rpc('content_publish_check', { p_entity: entity, p_id: id });
  return (data as string | null) ?? null;
}

/**
 * Le motif qui empêche de SUPPRIMER, ou `null`. Calculé par la BASE, comme
 * `publishBlocker` : l'écran grise le bouton avec la raison, et
 * `delete_content` relit la même fonction avant d'effacer quoi que ce soit.
 */
export async function deleteBlocker(
  client: SupabaseClient,
  entity: 'exercise' | 'text' | 'lesson' | 'faq_item' | 'plan',
  id: string,
): Promise<string | null> {
  const { data } = await client.rpc('content_delete_check', { p_entity: entity, p_id: id });
  return (data as string | null) ?? null;
}

/**
 * Ce brouillon n'a-t-il VRAIMENT servi à personne ?
 *
 * Jamais publié, jamais tenté. C'est ce qui autorise à changer le TYPE d'un
 * exercice : changer `reformulation` en `comprehension` sur une question déjà
 * répondue rendrait les tentatives enregistrées incomparables.
 *
 * La question passe par la base parce que l'équipe ne peut pas lire
 * `attempts` — ce sont les réponses d'enfants. La fonction répond oui ou non,
 * et ne montre rien.
 */
export async function exerciseIsUntouched(client: SupabaseClient, id: string): Promise<boolean> {
  const { data } = await client.rpc('exercise_is_untouched', { p_exercise_id: id });
  return data === true;
}

// ----------------------------------------------------- réglages du flux
/**
 * Les réglages qui décident des boutons affichés.
 *
 * Ils sont lus en base et jamais recopiés ici : si l'administration resserre
 * `content_review_required`, le bouton « Publier » disparaît du brouillon sans
 * qu'on redéploie. Et ce n'est pas une barrière — la garde de statut refuse de
 * toute façon la transition, même si l'écran proposait encore le bouton.
 */
export interface WorkflowSettings {
  reviewRequired: boolean;
  publishRoles: string[];
  archiveRoles: string[];
}

export async function getWorkflowSettings(client: SupabaseClient): Promise<WorkflowSettings> {
  const { data } = await client
    .from('app_settings')
    .select('key, value')
    .in('key', ['content_review_required', 'content_publish_roles', 'content_archive_roles']);

  const byKey = new Map((data ?? []).map((row) => [row.key, row.value]));

  const roles = (value: unknown, fallback: string[]): string[] =>
    Array.isArray(value) ? (value as string[]) : fallback;

  return {
    reviewRequired: byKey.get('content_review_required') === true,
    publishRoles: roles(byKey.get('content_publish_roles'), ['admin', 'editor']),
    archiveRoles: roles(byKey.get('content_archive_roles'), ['admin']),
  };
}

/** Les statuts vers lesquels cet élément peut aller, pour CE membre de l'équipe. */
export function allowedTransitions(
  status: ContentStatus,
  role: string,
  settings: WorkflowSettings,
): ContentStatus[] {
  const canPublish = settings.publishRoles.includes(role);
  const canArchive = settings.archiveRoles.includes(role);

  if (status === 'draft') {
    const next: ContentStatus[] = ['review'];
    if (canPublish && !settings.reviewRequired) next.push('published');
    return next;
  }

  if (status === 'review') {
    const next: ContentStatus[] = ['draft'];
    if (canPublish) next.unshift('published');
    return next;
  }

  if (status === 'published') {
    const next: ContentStatus[] = ['draft'];
    if (canArchive) next.push('archived');
    return next;
  }

  return ['draft'];
}

// ------------------------------------------------------------------- comptages
export interface StatusCount {
  status: ContentStatus;
  /**
   * `null` quand la base a refusé le comptage.
   *
   * Un comptage refusé n'est pas un comptage à zéro : l'écran doit pouvoir dire
   * « je ne sais pas » plutôt que d'annoncer un chiffre faux.
   */
  count: number | null;
}

/**
 * Compte les éléments d'un statut.
 *
 * `select('id')` ET NON `select('*')`, et c'est tout le défaut relevé à la
 * revue de la phase D : le tableau de bord affichait 0 partout alors que
 * `/admin/exercices` listait quatre exercices.
 *
 * Pourquoi. Depuis `20261107110000_hide_correct_answer.sql`, le privilège
 * SELECT sur `public.exercises` est posé COLONNE PAR COLONNE, et
 * `correct_choice_id` n'y est pas : la bonne réponse ne doit pas être lisible
 * par un client, et un privilège de colonne s'applique au RÔLE, donc aussi à
 * l'équipe éditoriale (qui la lit par `staff_exercise_answer`). Or `select('*')`
 * demande TOUTES les colonnes : Postgres refuse la requête entière, PostgREST
 * rend une erreur, et `count` arrive à `null`. Le `?? 0` transformait alors un
 * refus en « aucun exercice » — un zéro qui ressemble à une information.
 *
 * Nommer la colonne demande le seul privilège qu'on a, et l'erreur n'est plus
 * avalée : elle est remontée pour que l'écran ne mente plus jamais sur un
 * compte.
 */
async function countBy(
  client: SupabaseClient,
  table: ContentTable,
  status: ContentStatus,
): Promise<number | null> {
  const { count, error } = await client
    .from(table)
    .select('id', { count: 'exact', head: true })
    .eq('status', status);

  if (error) return null;
  return count ?? 0;
}

/** Les trois tables de contenu que l'équipe écrit et publie. */
export type ContentTable = 'exercises' | 'texts' | 'lessons';

export const CONTENT_TABLES: ContentTable[] = ['exercises', 'texts', 'lessons'];

export async function statusCounts(
  client: SupabaseClient,
  table: ContentTable,
): Promise<StatusCount[]> {
  const counts = await Promise.all(STATUSES.map((status) => countBy(client, table, status)));
  return STATUSES.map((status, index) => ({ status, count: counts[index] ?? null }));
}

/**
 * Les tuiles du tableau de bord : un nombre par statut, TOUT contenu confondu.
 *
 * Les trois tables sont additionnées parce que la question du matin ne porte
 * pas sur une table — « qu'est-ce qui attend une relecture » vaut pour un
 * exercice comme pour une leçon. Le détail par table reste une ligne plus bas.
 *
 * UN REFUS NE DEVIENT PAS UN ZÉRO. Si l'une des trois requêtes est refusée, le
 * total vaut `null` et la tuile dit « non disponible ». C'est exactement le
 * défaut relevé à la revue de la phase D : quatre exercices existaient, le
 * tableau de bord annonçait zéro, et rien ne disait que la question n'avait pas
 * eu de réponse.
 */
export async function contentTotals(
  client: SupabaseClient,
): Promise<Record<ContentStatus, number | null>> {
  const perTable = await Promise.all(CONTENT_TABLES.map((table) => statusCounts(client, table)));

  const totals = {} as Record<ContentStatus, number | null>;

  for (const status of STATUSES) {
    const counts = perTable.map((rows) => rows.find((row) => row.status === status)?.count ?? null);
    totals[status] = counts.some((count) => count === null)
      ? null
      : counts.reduce((sum, count) => (sum ?? 0) + (count ?? 0), 0);
  }

  return totals;
}

// --------------------------------------------------------------------- leçons
/**
 * Nature d'une section, reprise du schéma JSON : la liste est fermée des deux
 * côtés, et l'ajouter ici seulement ne suffirait pas.
 */
export const LESSON_SECTION_KINDS = ['notion', 'exemple', 'astuce'] as const;
export type LessonSectionKind = (typeof LESSON_SECTION_KINDS)[number];

export function isLessonSectionKind(value: unknown): value is LessonSectionKind {
  return typeof value === 'string' && (LESSON_SECTION_KINDS as readonly string[]).includes(value);
}

/**
 * Plafond du schéma JSON. Au-delà de vingt sections, ce n'est plus une leçon :
 * c'est un chapitre, et il se découpe en plusieurs leçons.
 */
export const MAX_LESSON_SECTIONS = 20;

/**
 * Nombre d'emplacements de section affichés par le formulaire.
 *
 * Deux de plus que ce qui est rempli, et six au minimum. C'est ce qui remplace
 * un bouton « Ajouter une section » en JavaScript : l'autrice remplit
 * l'emplacement vide suivant, enregistre, et deux nouveaux apparaissent. Le
 * formulaire reste rendu côté serveur et marche sans JavaScript — derrière un
 * filtre scolaire comme sur un vieil ordinateur.
 */
export function lessonSectionSlots(filled: number): number {
  return Math.min(Math.max(filled + 2, 6), MAX_LESSON_SECTIONS);
}

export interface LessonSection {
  heading: string;
  body: string;
  kind: LessonSectionKind | null;
}

export interface LessonBody {
  summary: string;
  sections: LessonSection[];
}

/** Contenu d'une leçon dans une langue, ou `null` si la langue n'existe pas. */
export function readLessonBody(content: unknown, lang: EditLang): LessonBody | null {
  const byLang = content as Record<string, unknown> | null;
  const payload = byLang?.[lang] as { summary?: unknown; sections?: unknown[] } | undefined;
  if (!payload) return null;

  const sections = Array.isArray(payload.sections) ? payload.sections : [];

  return {
    summary: typeof payload.summary === 'string' ? payload.summary : '',
    sections: sections.map((raw) => {
      const section = (raw ?? {}) as { heading?: unknown; body?: unknown; kind?: unknown };
      return {
        heading: typeof section.heading === 'string' ? section.heading : '',
        body: typeof section.body === 'string' ? section.body : '',
        kind: isLessonSectionKind(section.kind) ? section.kind : null,
      };
    }),
  };
}

/**
 * Les moitiés de section qui manquent : un titre sans contenu, ou l'inverse.
 *
 * `writeLessonBody` retire une section incomplète, et ce qui y était tapé
 * partait sans un mot. L'action refuse donc AVANT d'écrire, dans toutes les
 * langues. Un emplacement entièrement vide n'est pas une faute, même si une
 * nature y est choisie : rien n'y a été écrit.
 */
export function missingSectionParts(
  sections: readonly Pick<LessonSection, 'heading' | 'body'>[],
): { number: number; part: 'heading' | 'body' }[] {
  return sections.flatMap((section, index) => {
    const hasHeading = section.heading.trim().length > 0;
    const hasBody = section.body.trim().length > 0;
    if (hasHeading === hasBody) return [];
    return [{ number: index + 1, part: hasHeading ? ('body' as const) : ('heading' as const) }];
  });
}

/**
 * Réécrit UNE langue du contenu, en gardant les autres.
 *
 * Les sections vides sont retirées : un emplacement laissé blanc n'est pas une
 * section, et le schéma JSON refuserait un titre ou un corps vide. Une langue
 * entièrement vidée est retirée elle aussi, pour que la cascade de repli voie
 * un trou et retombe sur le français plutôt que d'afficher un blanc.
 */
export function writeLessonBody(
  content: unknown,
  lang: EditLang,
  body: LessonBody,
): Record<
  string,
  { summary: string; sections: { heading: string; body: string; kind?: string }[] }
> {
  type Payload = { summary: string; sections: { heading: string; body: string; kind?: string }[] };
  const byLang = ((content as Record<string, Payload> | null) ?? {}) as Record<string, Payload>;

  const sections = body.sections
    .filter((section) => section.heading.trim().length > 0 && section.body.trim().length > 0)
    .slice(0, MAX_LESSON_SECTIONS)
    .map((section) => ({
      heading: section.heading.trim(),
      body: section.body.trim(),
      ...(section.kind ? { kind: section.kind } : {}),
    }));

  if (body.summary.trim().length === 0 || sections.length === 0) {
    return Object.fromEntries(Object.entries(byLang).filter(([code]) => code !== lang));
  }

  return { ...byLang, [lang]: { summary: body.summary.trim(), sections } };
}

export interface AdminLesson {
  id: string;
  slug: string;
  subjectCode: string;
  levelCode: string;
  status: ContentStatus;
  title: unknown;
  content: unknown;
  mediaId: string | null;
  updatedAt: string;
  publishAt: string | null;
}

function toAdminLesson(row: {
  id: string;
  slug: string;
  subject_code: string;
  level_code: string;
  status: ContentStatus;
  title: unknown;
  content: unknown;
  media_id: string | null;
  updated_at: string;
  publish_at: string | null;
}): AdminLesson {
  return {
    id: row.id,
    slug: row.slug,
    subjectCode: row.subject_code,
    levelCode: row.level_code,
    status: row.status,
    title: row.title,
    content: row.content,
    mediaId: row.media_id,
    updatedAt: row.updated_at,
    publishAt: row.publish_at,
  };
}

const LESSON_COLUMNS =
  'id, slug, subject_code, level_code, status, title, content, media_id, updated_at, publish_at';

export async function listAdminLessons(
  client: SupabaseClient,
  filters: ExerciseFilters,
): Promise<AdminLesson[]> {
  let query = client
    .from('lessons')
    .select(LESSON_COLUMNS)
    .order('updated_at', { ascending: false })
    .limit(200);

  if (filters.status) query = query.eq('status', filters.status);
  if (filters.subjectCode) query = query.eq('subject_code', filters.subjectCode);
  if (filters.levelCode) query = query.eq('level_code', filters.levelCode);

  const { data } = await query;
  return (data ?? []).map(toAdminLesson);
}

export async function getAdminLesson(
  client: SupabaseClient,
  id: string,
): Promise<AdminLesson | null> {
  const { data } = await client.from('lessons').select(LESSON_COLUMNS).eq('id', id).maybeSingle();

  return data ? toAdminLesson(data) : null;
}

/** Titre d'une leçon dans la langue d'affichage : pour les listes et les liens. */
export function lessonTitle(lesson: AdminLesson, locale: Locale): string {
  return pick(lesson.title, locale, lesson.slug);
}
