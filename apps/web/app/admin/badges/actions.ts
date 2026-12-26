'use server';

import { redirect } from 'next/navigation';
import type { Translator } from '@over-learn/i18n';
import { dbErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, typedFields, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { buildBadgeRule, isRuleKind, type RuleKind } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';
import { mergeLanguages } from '@/lib/translatable';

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
 *
 * Un refus répond, il ne redirige pas : la saisie revient dans le formulaire
 * (voir lib/form-state.ts).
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

/** Un taux de réussite se mesure dans UNE matière : sans elle, rien à évaluer. */
function lacksSubject(kind: RuleKind, rule: RuleInput): boolean {
  return kind === 'subject_mastery' && rule.subjectCode.length === 0;
}

function missingSubject(
  previous: FormState,
  t: Translator,
  values: Record<string, string>,
): FormState {
  const required = t('common.required');
  return refused(previous, `${t('admin.badge.rule.subject')} · ${required}`, values, {
    rule_subject: required,
  });
}

export async function createBadgeAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const code = String(formData.get('code') ?? '').trim();
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const iconName = String(formData.get('icon_name') ?? '').trim();
  const sortOrder = Math.trunc(Number(formData.get('sort_order') ?? 0));
  const kind = formData.get('rule_kind');
  const rule = readRule(formData);

  const { client, state } = await requireStaff();
  const { t } = await getPage(client, state.locale);
  const values = typedFields(formData, ['rule_without_hints']);
  const no = (key: string): FormState => refused(previous, t(key), values);

  if (!CODE.test(code)) return no('admin.error.slug');
  if (label.length === 0 || description.length === 0) return no('admin.error.frRequired');
  if (!isRuleKind(kind)) return no('error.generic');
  if (lacksSubject(kind, rule)) return missingSubject(previous, t, values);

  const { error } = await client.from('badges').insert({
    code,
    label: { fr: label },
    description: { fr: description },
    icon_name: iconName.length > 0 ? iconName : 'star',
    sort_order: Number.isFinite(sortOrder) ? sortOrder : 0,
    rule: buildBadgeRule(kind, rule),
  });

  if (error) return no(dbErrorKey(error));

  redirect(`${PAGE}?ok=admin.created`);
}

export async function updateBadgeAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const code = String(formData.get('code') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const iconName = String(formData.get('icon_name') ?? '').trim();
  const sortOrder = Math.trunc(Number(formData.get('sort_order') ?? 0));
  const kind = String(formData.get('rule_kind') ?? '');
  const rule = readRule(formData);

  const { client, state } = await requireStaff();
  const { t } = await getPage(client, state.locale);
  const values = typedFields(formData, ['rule_without_hints']);
  const no = (key: string): FormState => refused(previous, t(key), values);

  if (label.length === 0 || description.length === 0) return no('admin.error.frRequired');

  // Un badge sans condition le RESTE tant que personne n'en choisit une :
  // corriger son nom ne doit pas lui en donner une au passage. Le formulaire
  // n'offre ce choix vide que dans ce cas.
  if (kind.length > 0 && !isRuleKind(kind)) return no('error.generic');
  const chosen = isRuleKind(kind) ? kind : null;
  if (chosen && lacksSubject(chosen, rule)) {
    return missingSubject(previous, t, values);
  }

  const { data: current } = await client
    .from('badges')
    .select('label, description')
    .eq('code', code)
    .maybeSingle();

  if (!current) return no('error.OL034');

  const refusal = writeErrorKey(
    await client
      .from('badges')
      .update({
        label: mergeLanguages(current.label, { fr: label }) ?? { fr: label },
        description: mergeLanguages(current.description, { fr: description }) ?? {
          fr: description,
        },
        ...(iconName.length > 0 ? { icon_name: iconName } : {}),
        sort_order: Number.isFinite(sortOrder) ? sortOrder : 0,
        ...(chosen ? { rule: buildBadgeRule(chosen, rule) } : {}),
      })
      .eq('code', code)
      .select('code'),
  );
  if (refusal) return no(refusal);

  redirect(`${PAGE}?ok=admin.saved`);
}
