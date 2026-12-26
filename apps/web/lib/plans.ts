import type { SupabaseClient } from '@over-learn/db';
import { applyTypography, DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';

/**
 * LES FORMULES D'ABONNEMENT — lecture.
 *
 * Le site public, l'écran d'abonnement du parent et l'administration lisent la
 * même table. Aucun montant n'est écrit dans le code : un prix qui change se
 * change dans `/admin/formules`, et il change partout à la fois.
 *
 * Ce que la RLS garantit, et que ce fichier ne refait pas : un visiteur et une
 * famille ne lisent que les formules ACTIVES ; seul un administrateur voit les
 * autres. `listActivePlans` ne filtre donc pas sur `is_active` pour se protéger
 * — elle le fait pour que l'administration, qui voit tout, n'affiche pas sur
 * le site une formule en préparation.
 */

export type BillingInterval = 'month' | 'year';

export interface Plan {
  id: string;
  code: string;
  name: string;
  features: string[];
  /** `null` tant que le montant n'est pas décidé (formule inactive). */
  amountCents: number | null;
  currency: string;
  interval: BillingInterval;
  trialDays: number;
  isActive: boolean;
  isDemo: boolean;
  sortOrder: number;
  stripeLookupKey: string | null;
  stripePriceId: string | null;
}

/** Les champs bruts, par langue : ce que l'éditeur de l'administration modifie. */
export interface PlanRow extends Omit<Plan, 'name' | 'features'> {
  name: Record<string, string>;
  features: Record<string, string[]>;
}

const COLUMNS =
  'id, code, name, features, amount_cents, currency, billing_interval, trial_days, is_active, is_demo, sort_order, stripe_lookup_key, stripe_price_id';

interface Raw {
  id: string;
  code: string;
  name: unknown;
  features: unknown;
  amount_cents: number | null;
  currency: string;
  billing_interval: BillingInterval;
  trial_days: number;
  is_active: boolean;
  is_demo: boolean;
  sort_order: number;
  stripe_lookup_key: string | null;
  stripe_price_id: string | null;
}

function toRow(raw: Raw): PlanRow {
  return {
    id: raw.id,
    code: raw.code,
    name: (raw.name ?? {}) as Record<string, string>,
    features: (raw.features ?? {}) as Record<string, string[]>,
    amountCents: raw.amount_cents,
    currency: raw.currency,
    interval: raw.billing_interval,
    trialDays: raw.trial_days,
    isActive: raw.is_active,
    isDemo: raw.is_demo,
    sortOrder: raw.sort_order,
    stripeLookupKey: raw.stripe_lookup_key,
    stripePriceId: raw.stripe_price_id,
  };
}

/** La formule dans une langue : repli sur le français, typographie posée. */
function localize(row: PlanRow, locale: Locale): Plan {
  const name = row.name[locale] ?? row.name[DEFAULT_LOCALE] ?? row.code;
  const features = row.features[locale] ?? row.features[DEFAULT_LOCALE] ?? [];
  return {
    ...row,
    name: applyTypography(name, locale),
    features: features.map((line) => applyTypography(line, locale)),
  };
}

/** Les formules en vente, dans l'ordre choisi par l'administration. */
export async function listActivePlans(client: SupabaseClient, locale: Locale): Promise<Plan[]> {
  const { data } = await client
    .from('plans')
    .select(COLUMNS)
    .eq('is_active', true)
    .order('sort_order')
    .order('code');

  return ((data ?? []) as Raw[]).map((raw) => localize(toRow(raw), locale));
}

/**
 * Toutes les formules, brutes : pour l'administration (la RLS réserve aux admins).
 *
 * `null` quand la lecture a échoué : ce n'est pas la même chose qu'aucune formule.
 */
export async function readAllPlans(client: SupabaseClient): Promise<PlanRow[] | null> {
  const { data, error } = await client
    .from('plans')
    .select(COLUMNS)
    .order('sort_order')
    .order('code');
  return error ? null : ((data ?? []) as Raw[]).map(toRow);
}

export async function listAllPlans(client: SupabaseClient): Promise<PlanRow[]> {
  return (await readAllPlans(client)) ?? [];
}

export async function getPlanByCode(client: SupabaseClient, code: string): Promise<PlanRow | null> {
  const { data } = await client.from('plans').select(COLUMNS).eq('code', code).maybeSingle();
  return data ? toRow(data as Raw) : null;
}
