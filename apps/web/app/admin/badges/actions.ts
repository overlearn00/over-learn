'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey } from '@/lib/errors';
import { buildBadgeRule, isRuleKind } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * ÉCRITURE D'UN BADGE.
 *
 * La règle d'obtention est une DONNÉE, validée par un schéma JSON versionné
 * (`badge-rule.v1`). L'écran n'offre donc pas de champ libre : il propose les
 * trois conditions que la base sait évaluer, et construit le JSON lui-même.
 *
 * Pourquoi ce n'est pas une rigidité : une règle d'un type inconnu serait
 * acceptée par la colonne mais jamais évaluée. Le badge existerait, personne
 * ne le gagnerait, et personne ne comprendrait pourquoi.
 */

const PAGE = '/admin/badges';
const CODE = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

interface RuleInput {
  count: number;
  withoutHints: boolean;
  subjectCode: string;
  thresholdPct: number;
  minAnswers: number;
}

function readRule(formData: FormData): RuleInput {
  return {
    count: Math.trunc(Number(formData.get('rule_count') ?? 0)),
    withoutHints: formData.get('rule_without_hints') === '1',
    subjectCode: String(formData.get('rule_subject') ?? '').trim(),
    thresholdPct: Math.trunc(Number(formData.get('rule_threshold') ?? 0)),
    minAnswers: Math.trunc(Number(formData.get('rule_min_answers') ?? 0)),
  };
}

export async function createBadgeAction(formData: FormData): Promise<void> {
  const code = String(formData.get('code') ?? '').trim();
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const iconName = String(formData.get('icon_name') ?? '').trim();
  const sortOrder = Math.trunc(Number(formData.get('sort_order') ?? 0));
  const kind = formData.get('rule_kind');

  if (!CODE.test(code)) redirect(`${PAGE}?e=admin.error.slug`);
  if (label.length === 0 || description.length === 0) {
    redirect(`${PAGE}?e=admin.error.frRequired`);
  }
  if (!isRuleKind(kind)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff();

  const { error } = await client.from('badges').insert({
    code,
    label: { fr: label },
    description: { fr: description },
    icon_name: iconName.length > 0 ? iconName : 'star',
    sort_order: Number.isFinite(sortOrder) ? sortOrder : 0,
    rule: buildBadgeRule(kind, readRule(formData)),
  });

  if (error) redirect(`${PAGE}?e=${dbErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.created`);
}

export async function updateBadgeAction(formData: FormData): Promise<void> {
  const code = String(formData.get('code') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const iconName = String(formData.get('icon_name') ?? '').trim();
  const sortOrder = Math.trunc(Number(formData.get('sort_order') ?? 0));
  const kind = formData.get('rule_kind');

  if (label.length === 0 || description.length === 0) {
    redirect(`${PAGE}?e=admin.error.frRequired`);
  }
  if (!isRuleKind(kind)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff();

  const { data: current } = await client
    .from('badges')
    .select('label, description')
    .eq('code', code)
    .maybeSingle();

  if (!current) redirect(`${PAGE}?e=error.OL034`);

  const existingLabel = (current.label as Record<string, string> | null) ?? {};
  const existingDescription = (current.description as Record<string, string> | null) ?? {};

  const { error } = await client
    .from('badges')
    .update({
      label: { ...existingLabel, fr: label },
      description: { ...existingDescription, fr: description },
      ...(iconName.length > 0 ? { icon_name: iconName } : {}),
      sort_order: Number.isFinite(sortOrder) ? sortOrder : 0,
      rule: buildBadgeRule(kind, readRule(formData)),
    })
    .eq('code', code);

  if (error) redirect(`${PAGE}?e=${dbErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.saved`);
}
