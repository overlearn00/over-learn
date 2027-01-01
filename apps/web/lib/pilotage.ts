import type { Json, SupabaseClient } from '@over-learn/db';
import type { ContentStatus } from '@/lib/admin';
import { rpcErrorKey } from '@/lib/errors';

/**
 * LECTURES DE PILOTAGE (phase 3b) : textes d'interface, réglages, badges,
 * pièces d'avatar, textes légaux.
 *
 * Toutes ces tables étaient déjà lisibles — `ui_strings` et `app_settings` le
 * sont même publiquement, parce qu'un libellé s'affiche avant toute connexion
 * et qu'une limite d'enfants s'annonce sur l'écran d'ajout. Ce qui change ici,
 * c'est l'écriture, et c'est la base qui la garde.
 */

// --------------------------------------------------------- textes d'interface
export interface UiStringRow {
  key: string;
  lang: string;
  value: string;
  context: string | null;
}

/**
 * Les textes d'une langue, filtrés par un morceau de clé ou de valeur.
 *
 * La recherche porte sur la clé ET sur le texte français : on cherche
 * rarement `common.save`, on cherche « Enregistrer ».
 */
export async function searchUiStrings(
  client: SupabaseClient,
  lang: string,
  needle: string,
  limit = 60,
): Promise<UiStringRow[]> {
  let query = client
    .from('ui_strings')
    .select('key, lang, value, context')
    .eq('lang', lang)
    .order('key')
    .limit(limit);

  if (needle.length > 0) {
    // ENTRE GUILLEMETS : dans un `or(...)`, une virgule ou une parenthèse sépare
    // les conditions. Sans eux, chercher « Salut, Lina » ne trouvait rien.
    const pattern = `"%${needle.replace(/["\\]/gu, '\\$&')}%"`;
    query = query.or(`key.ilike.${pattern},value.ilike.${pattern}`);
  }

  const { data } = await query;
  return data ?? [];
}

export async function getUiString(
  client: SupabaseClient,
  key: string,
  lang: string,
): Promise<UiStringRow | null> {
  const { data } = await client
    .from('ui_strings')
    .select('key, lang, value, context')
    .eq('key', key)
    .eq('lang', lang)
    .maybeSingle();

  return data ?? null;
}

export interface UiStringRevision {
  id: string;
  revision: number;
  previousValue: string | null;
  changedAt: string;
}

export async function listUiStringRevisions(
  client: SupabaseClient,
  key: string,
  lang: string,
): Promise<UiStringRevision[]> {
  const { data } = await client
    .from('ui_string_revisions')
    .select('id, revision, previous_value, changed_at')
    .eq('key', key)
    .eq('lang', lang)
    .order('revision', { ascending: false })
    .limit(20);

  return (data ?? []).map((row) => ({
    id: row.id,
    revision: row.revision,
    previousValue: row.previous_value,
    changedAt: row.changed_at,
  }));
}

/** Clés présentes en français et absentes dans la langue demandée. */
export async function listMissingTranslations(
  client: SupabaseClient,
  lang: string,
): Promise<{ key: string; french: string }[]> {
  const { data } = await client.rpc('ui_strings_missing', { p_lang: lang });
  return (data as { key: string; french: string }[] | null) ?? [];
}

// ----------------------------------------------------------------- réglages
/**
 * `media` (phase F) : une image de la médiathèque, ou rien. Son champ n'est pas
 * dessiné dans l'écran des réglages mais dans « Contenu du site », où la liste
 * des images publiées a du sens — un identifiant tapé à la main n'en aurait
 * aucun.
 *
 * `email` : une adresse électronique, ou rien. Le vide est une VALEUR (« ne
 * rien afficher »), contrairement à `text` que la base refuse vide.
 */
export type SettingKind = 'int' | 'bool' | 'enum' | 'text' | 'roles' | 'media' | 'email';

export interface SettingEditor {
  kind: SettingKind;
  min?: number;
  max?: number;
  options?: string[];
  group?: string;
  readonly?: boolean;
}

export interface SettingRow {
  key: string;
  value: Json;
  description: string | null;
  editor: SettingEditor | null;
}

/**
 * Les réglages, avec la description de leur champ.
 *
 * Cette description vient de la BASE (`app_settings.editor`) et non du code :
 * un réglage ajouté par migration apparaît donc dans l'écran sans qu'on
 * redéploie le web, avec ses bornes. Recopier ces bornes ici les ferait
 * diverger de celles que le trigger applique vraiment.
 */
export async function listSettings(client: SupabaseClient): Promise<SettingRow[]> {
  const { data } = await client
    .from('app_settings')
    .select('key, value, description, editor')
    .order('key');

  return (data ?? []).map((row) => ({
    key: row.key,
    value: row.value,
    description: row.description,
    editor: (row.editor as SettingEditor | null) ?? null,
  }));
}

/** Les réglages regroupés, dans l'ordre d'apparition des groupes. */
export function groupSettings(rows: SettingRow[]): { group: string; rows: SettingRow[] }[] {
  const groups = new Map<string, SettingRow[]>();

  for (const row of rows) {
    const group = row.editor?.group ?? 'contenu';
    const bucket = groups.get(group);
    if (bucket) bucket.push(row);
    else groups.set(group, [row]);
  }

  return [...groups.entries()].map(([group, grouped]) => ({ group, rows: grouped }));
}

// ------------------------------------------------------------------- badges
export interface BadgeRow {
  code: string;
  label: unknown;
  description: unknown;
  iconName: string;
  status: ContentStatus;
  sortOrder: number;
  rule: Json;
}

export async function listBadges(client: SupabaseClient): Promise<BadgeRow[]> {
  const { data } = await client
    .from('badges')
    .select('code, label, description, icon_name, status, sort_order, rule')
    .order('sort_order');

  return (data ?? []).map((row) => ({
    code: row.code,
    label: row.label,
    description: row.description,
    iconName: row.icon_name,
    status: row.status,
    sortOrder: row.sort_order,
    rule: row.rule,
  }));
}

export const RULE_KINDS = ['correct_answers', 'streak_days', 'subject_mastery'] as const;
export type RuleKind = (typeof RULE_KINDS)[number];

export function isRuleKind(value: unknown): value is RuleKind {
  return typeof value === 'string' && (RULE_KINDS as readonly string[]).includes(value);
}

/**
 * Construit une règle de badge depuis un formulaire.
 *
 * Les formes possibles sont CLOSES, et c'est le schéma JSON de la base qui le
 * dit : une règle d'un type inconnu serait acceptée par la colonne mais jamais
 * évaluée, donc un badge impossible à gagner sans que personne ne comprenne
 * pourquoi. L'écran n'offre donc pas de champ libre.
 */
export function buildBadgeRule(
  kind: RuleKind,
  values: {
    count: number;
    withoutHints: boolean;
    subjectCode: string;
    thresholdPct: number;
    minAnswers: number;
  },
): Json {
  if (kind === 'streak_days') {
    return { type: 'streak_days', count: values.count };
  }

  if (kind === 'subject_mastery') {
    return {
      type: 'subject_mastery',
      subject_code: values.subjectCode,
      threshold_pct: values.thresholdPct,
      min_answers: values.minAnswers,
    };
  }

  return {
    type: 'correct_answers',
    count: values.count,
    ...(values.withoutHints ? { without_hints: true } : {}),
    ...(values.subjectCode.length > 0 ? { subject_code: values.subjectCode } : {}),
  };
}

/** La règle en une phrase, pour l'afficher sans montrer du JSON à Aïda. */
export function describeBadgeRule(
  rule: Json,
  t: (key: string, vars?: Record<string, string | number>) => string,
  subjectLabel: (code: string) => string,
): string {
  const parsed = rule as { type?: string; [key: string]: unknown } | null;
  if (!parsed?.type) return '';

  if (parsed.type === 'streak_days') {
    return t('badge.rule.streak', { count: Number(parsed.count ?? 0) });
  }

  if (parsed.type === 'subject_mastery') {
    return t('badge.rule.mastery', {
      pct: Number(parsed.threshold_pct ?? 0),
      subject: subjectLabel(String(parsed.subject_code ?? '')),
      min: Number(parsed.min_answers ?? 0),
    });
  }

  const sentence = t(
    parsed.without_hints === true ? 'badge.rule.correctNoHints' : 'badge.rule.correct',
    { count: Number(parsed.count ?? 0) },
  );

  // La phrase ne dit pas la matière, alors qu'elle change ce qu'il faut faire
  // pour gagner le badge. Elle est donc nommée à côté.
  const subject = String(parsed.subject_code ?? '');
  return subject.length > 0 ? `${sentence} · ${subjectLabel(subject)}` : sentence;
}

// ----------------------------------------------------------- pièces d'avatar
export interface AvatarItemRow {
  key: string;
  category: string;
  label: unknown;
  shapeKey: string;
  unlockBadgeCode: string | null;
  sortOrder: number;
  status: ContentStatus;
}

export async function listAvatarItems(client: SupabaseClient): Promise<AvatarItemRow[]> {
  const { data } = await client
    .from('avatar_items')
    .select('key, category, label, shape_key, unlock_badge_code, sort_order, status')
    .order('category')
    .order('sort_order');

  return (data ?? []).map((row) => ({
    key: row.key,
    category: row.category,
    label: row.label,
    shapeKey: row.shape_key,
    unlockBadgeCode: row.unlock_badge_code,
    sortOrder: row.sort_order,
    status: row.status,
  }));
}

// -------------------------------------------------------------- textes légaux
export interface LegalDocumentRow {
  id: string;
  docType: 'terms' | 'privacy';
  version: string;
  title: unknown;
  body: unknown;
  publishedAt: string | null;
}

export async function listLegalDocuments(client: SupabaseClient): Promise<LegalDocumentRow[]> {
  const { data } = await client
    .from('legal_documents')
    .select('id, doc_type, version, title, body, published_at')
    .order('doc_type')
    .order('created_at', { ascending: false });

  return (data ?? []).map((row) => ({
    id: row.id,
    docType: row.doc_type,
    version: row.version,
    title: row.title,
    body: row.body,
    publishedAt: row.published_at,
  }));
}

// ------------------------------------------------------------------- équipe
export interface StaffMember {
  userId: string;
  email: string;
  role: string;
  since: string;
}

/**
 * Les membres de l'équipe avec leur adresse.
 *
 * Passe par une fonction en base : lister les membres demande de joindre
 * `auth.users`, qu'un client ne peut pas lire. La fonction vérifie elle-même
 * que l'appelant est administrateur — ce ne sont pas des adresses de clients,
 * mais ce sont des adresses.
 */
export async function listStaff(client: SupabaseClient): Promise<StaffMember[]> {
  const { data } = await client.rpc('staff_list');

  return (
    (data as { user_id: string; email: string; role: string; since: string }[] | null) ?? []
  ).map((row) => ({
    userId: row.user_id,
    email: row.email,
    role: row.role,
    since: row.since,
  }));
}

// ------------------------------------------------------- paiements à vérifier
export interface BillingAlert {
  /** Absent : elle se ferme d'elle-même. */
  id: string | null;
  kind: string;
  /** Un identifiant de Stripe, à chercher dans son tableau de bord. */
  reference: string;
}

/** Ce que le paiement demande de regarder à la main. La base réserve aux administrateurs. */
export async function listBillingAlerts(client: SupabaseClient): Promise<BillingAlert[]> {
  const { data } = await client.rpc('billing_alerts_open');
  return (data as unknown as BillingAlert[] | null) ?? [];
}

// ------------------------------------------------------------------ journal
export interface AuditEntry {
  id: string;
  actorId: string | null;
  action: string;
  entityType: string;
  /**
   * La ligne visée, ou `null` quand le geste n'en vise aucune — une recherche
   * de famille sans résultat, par exemple.
   */
  entityId: string | null;
  details: Json;
  occurredAt: string;
}

export async function listAuditLog(client: SupabaseClient, limit = 100): Promise<AuditEntry[]> {
  const { data } = await client
    .from('admin_audit_log')
    .select('id, actor_id, action, entity_type, entity_id, details, occurred_at')
    .order('occurred_at', { ascending: false })
    .limit(limit);

  return (data ?? []).map((row) => ({
    id: row.id,
    actorId: row.actor_id,
    action: row.action,
    entityType: row.entity_type,
    entityId: row.entity_id,
    details: row.details,
    occurredAt: row.occurred_at,
  }));
}

/**
 * DE QUOI PARLE UNE LIGNE DE JOURNAL.
 *
 * La photo du titre d'abord : c'est ce qu'une personne reconnaît, et elle
 * survit à la suppression de l'élément — une jointure ne dirait que le titre
 * d'aujourd'hui, et rien du tout sur ce qui n'existe plus (recette du
 * 11 novembre 2026, n° 10).
 *
 * L'identifiant ensuite, pour les gestes qui n'ont pas de titre : un réglage,
 * un rôle d'équipe. Et rien du tout pour une recherche sans résultat, qui ne
 * vise aucune ligne.
 */
export function auditSubject(entry: AuditEntry): string | undefined {
  const details = entry.details as Record<string, unknown> | null;
  const title = typeof details?.title === 'string' ? details.title.trim() : '';
  if (title.length > 0) return title;
  return entry.entityId ?? undefined;
}

// --------------------------------------------------------------- assistance
export interface FamilyRecord {
  parentId: string;
  displayName: string | null;
  locale: string;
  isTestAccount: boolean;
  createdAt: string;
  consentIsCurrent: boolean;
  subscriptionStatus: string;
  children: { first_name: string; level_code: string }[];
}

/**
 * L'état d'un compte famille, par adresse EXACTE.
 *
 * Ce qu'on en reçoit : consentement, abonnement, prénoms et niveaux. Ce qu'on
 * n'en reçoit pas : les réponses de l'enfant, ses messages, son avatar.
 * L'assistance n'a aucune raison de lire le travail d'un enfant, et la
 * fonction en base ne le rend pas — l'écran ne peut donc pas l'afficher même
 * par erreur.
 *
 * Chaque consultation est inscrite au journal, côté base.
 *
 * « Aucun compte » et « la lecture a échoué » sont deux réponses. Les confondre
 * faisait dire à une famille qu'elle n'avait pas de compte pendant une panne.
 */
export async function findFamily(
  client: SupabaseClient,
  email: string,
): Promise<{ family: FamilyRecord | null; errorKey: string | null }> {
  const { data, error } = await client.rpc('find_family', { p_email: email });
  if (error) return { family: null, errorKey: rpcErrorKey(error) };
  if (!data) return { family: null, errorKey: null };

  const row = data as {
    parent_id: string;
    display_name: string | null;
    locale: string;
    is_test_account: boolean;
    created_at: string;
    consent_is_current: boolean;
    subscription_status: string;
    children: { first_name: string; level_code: string }[];
  };

  return {
    family: {
      parentId: row.parent_id,
      displayName: row.display_name,
      locale: row.locale,
      isTestAccount: row.is_test_account,
      createdAt: row.created_at,
      consentIsCurrent: row.consent_is_current,
      subscriptionStatus: row.subscription_status,
      children: row.children ?? [],
    },
    errorKey: null,
  };
}
