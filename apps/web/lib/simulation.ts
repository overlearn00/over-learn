import type { SupabaseClient } from '@over-learn/db';

/**
 * LES OUTILS DE SIMULATION, VUS DE L'APPLICATION.
 *
 * Tout ce qui compte est en base (`supabase/migrations/20261107160000_simulation.sql`) :
 * l'exigence d'être administrateur, le refus des comptes réels, et surtout le
 * CALCUL DE L'HEURE SIMULÉE. Ce fichier ne recalcule rien — il relaie.
 *
 * Pourquoi insister : si l'écran faisait « maintenant + décalage » de son
 * côté, il pourrait afficher une heure que la base n'applique pas. Un outil de
 * simulation qui se trompe d'une heure est pire que pas d'outil, parce qu'on
 * en déduit de faux diagnostics sur les séries et les abonnements.
 */

export interface TestChildSummary {
  childId: string;
  firstName: string;
  levelCode: string;
}

export interface TestFamily {
  parentId: string;
  displayName: string | null;
  createdAt: string;
  offsetSeconds: number;
  /** L'heure que la base applique à ce compte, calculée par `app_now`. */
  simulatedNow: string;
  realNow: string;
  consentIsCurrent: boolean;
  subscriptionStatus: string;
  children: TestChildSummary[];
}

interface TestFamilyRow {
  parent_id: string;
  display_name: string | null;
  created_at: string;
  offset_seconds: number;
  simulated_now: string;
  real_now: string;
  consent_is_current: boolean;
  subscription_status: string;
  children: { child_id: string; first_name: string; level_code: string }[] | null;
}

function toFamily(row: TestFamilyRow): TestFamily {
  return {
    parentId: row.parent_id,
    displayName: row.display_name,
    createdAt: row.created_at,
    offsetSeconds: row.offset_seconds,
    simulatedNow: row.simulated_now,
    realNow: row.real_now,
    consentIsCurrent: row.consent_is_current,
    subscriptionStatus: row.subscription_status,
    children: (row.children ?? []).map((child) => ({
      childId: child.child_id,
      firstName: child.first_name,
      levelCode: child.level_code,
    })),
  };
}

export async function listTestFamilies(client: SupabaseClient): Promise<TestFamily[]> {
  const { data } = await client.rpc('test_families');
  return ((data as TestFamilyRow[] | null) ?? []).map(toFamily);
}

export interface TestChildView {
  childId: string;
  parentId: string;
  firstName: string;
  levelCode: string;
  avatar: Record<string, string>;
  simulatedNow: string;
  answered: number;
  correct: number;
  distinctDays: number;
  badges: { code: string; awardedAt: string }[];
}

/**
 * L'instantané d'un enfant d'une famille de test.
 *
 * `null` n'est pas une erreur à masquer : c'est ce que rend la base quand le
 * profil n'existe pas. En revanche, un enfant de famille RÉELLE fait lever la
 * fonction (OL053) — l'erreur remonte donc, et c'est voulu : ce refus doit se
 * voir, pas se transformer en page vide.
 */
export async function getTestChildView(
  client: SupabaseClient,
  childId: string,
): Promise<TestChildView | null> {
  const { data } = await client.rpc('test_child_view', { p_child_id: childId });
  if (!data) return null;

  const row = data as {
    child_id: string;
    parent_id: string;
    first_name: string;
    level_code: string;
    avatar: Record<string, string> | null;
    simulated_now: string;
    answered: number;
    correct: number;
    distinct_days: number;
    badges: { code: string; awarded_at: string }[] | null;
  };

  return {
    childId: row.child_id,
    parentId: row.parent_id,
    firstName: row.first_name,
    levelCode: row.level_code,
    avatar: row.avatar ?? {},
    simulatedNow: row.simulated_now,
    answered: Number(row.answered),
    correct: Number(row.correct),
    distinctDays: Number(row.distinct_days),
    badges: (row.badges ?? []).map((badge) => ({ code: badge.code, awardedAt: badge.awarded_at })),
  };
}

/** Un jour, en secondes : l'écran parle en jours, la base en secondes. */
export const SECONDS_PER_DAY = 86_400;

export interface SimulationState {
  /** Les outils sont-ils ouverts sur cet environnement ? Faux en production. */
  enabled: boolean;
  /**
   * Les suffixes d'adresse autorisés pour un compte de test.
   *
   * Une LISTE, et non la chaîne brute du réglage : la virgule qui les sépare en
   * base n'est pas une virgule de phrase, et l'écran doit l'énoncer avec les
   * règles de sa langue (`formatList`).
   */
  emailDomains: string[];
}

/**
 * L'état des outils de simulation, pour l'écran.
 *
 * Les deux informations viennent de la base : un écran qui lirait sa propre
 * copie des domaines réservés finirait par en proposer d'autres que ceux que
 * le trigger accepte, et le refus arriverait après la création du compte.
 */
export async function getSimulationState(client: SupabaseClient): Promise<SimulationState> {
  const { data } = await client.rpc('simulation_state');
  const row = (data ?? {}) as { enabled?: boolean; email_domains?: string };

  return {
    enabled: row.enabled === true,
    // Le réglage est une chaîne séparée par des virgules, parce que c'est ce
    // que le trigger de garde relit. Le découpage est fait ICI, une fois, pour
    // que l'écran n'ait jamais la chaîne brute entre les mains.
    emailDomains: (row.email_domains ?? '')
      .split(',')
      .map((domain) => domain.trim())
      .filter((domain) => domain.length > 0),
  };
}
