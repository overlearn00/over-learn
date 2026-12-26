'use client';

import { Fragment } from 'react';
import type { Json } from '@over-learn/db';
import { createBadgeAction, updateBadgeAction } from '@/app/admin/badges/actions';
import { ActionStatus, Checkbox, Field, SelectField, Submit, TextArea } from '@/components/ui';
import type { Notice } from '@/lib/form-state';
import { isRuleKind } from '@/lib/pilotage';
import type { SelectOption } from '@/lib/select-options';
import { useKeptForm } from '@/lib/use-kept-form';

export interface BadgeFormLabels {
  code: string;
  label: string;
  description: string;
  icon: string;
  iconHint: string;
  order: string;
  rule: string;
  ruleNone: string;
  ruleKinds: SelectOption[];
  count: string;
  withoutHints: string;
  subject: string;
  subjectAny: string;
  threshold: string;
  minAnswers: string;
  minAnswersHint: string;
  save: string;
}

/**
 * Un badge, à créer (`stored` absent) ou à modifier.
 *
 * Tous les champs des trois formes de condition sont affichés ensemble, et le
 * type choisi décide de ceux qui sont LUS. Sans JavaScript, c'est la seule
 * façon de rester honnête : masquer des champs avec du CSS les laisserait dans
 * le formulaire, et les afficher par étapes demanderait une page de plus pour
 * chaque type.
 */
export function BadgeForm({
  stored,
  subjects,
  labels,
  notice,
}: {
  stored?: {
    code: string;
    label: string;
    description: string;
    iconName: string;
    sortOrder: number;
    rule: Json;
  };
  subjects: SelectOption[];
  labels: BadgeFormLabels;
  /** Le message de l'adresse : il n'y a qu'UNE zone `aria-live` par écran. */
  notice?: Notice | undefined;
}) {
  const { state, action, value, checked } = useKeptForm(
    stored ? updateBadgeAction : createBadgeAction,
  );

  const rule = (stored?.rule as Record<string, unknown> | null | undefined) ?? {};

  // Un badge enregistré sans condition, ou d'un genre que l'écran ne connaît
  // pas, n'en présélectionne AUCUNE : corriger son nom lui donnait sinon « une
  // bonne réponse » sans prévenir.
  const ruleUnknown = stored !== undefined && !isRuleKind(rule.type);
  const kind = ruleUnknown ? '' : String(rule.type ?? 'correct_answers');

  return (
    <form action={action} className="ol-stack ol-stack--tight">
      {stored ? <input name="code" type="hidden" value={stored.code} /> : null}
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      <Fragment key={state.revision}>
        {stored ? null : (
          <Field
            autoComplete="off"
            defaultValue={value('code', '')}
            label={labels.code}
            name="code"
          />
        )}
        <Field
          defaultValue={value('label', stored?.label ?? '')}
          label={labels.label}
          name="label"
        />
        <TextArea
          defaultValue={value('description', stored?.description ?? '')}
          label={labels.description}
          name="description"
          rows={2}
        />
        <Field
          defaultValue={value('icon_name', stored?.iconName ?? '')}
          hint={labels.iconHint}
          label={labels.icon}
          name="icon_name"
        />
        <Field
          defaultValue={value('sort_order', String(stored?.sortOrder ?? 0))}
          inputMode="numeric"
          label={labels.order}
          name="sort_order"
        />

        <SelectField
          defaultValue={value('rule_kind', kind)}
          label={labels.rule}
          name="rule_kind"
          options={[
            ...(ruleUnknown ? [{ value: '', label: labels.ruleNone }] : []),
            ...labels.ruleKinds,
          ]}
          required={!ruleUnknown}
        />
        <Field
          defaultValue={value('rule_count', String(rule.count ?? 1))}
          inputMode="numeric"
          label={labels.count}
          name="rule_count"
          required={false}
        />
        <Checkbox
          defaultChecked={checked('rule_without_hints', rule.without_hints === true)}
          label={labels.withoutHints}
          name="rule_without_hints"
        />
        <SelectField
          defaultValue={value('rule_subject', String(rule.subject_code ?? ''))}
          error={state.errors.rule_subject}
          label={labels.subject}
          name="rule_subject"
          options={[{ value: '', label: labels.subjectAny }, ...subjects]}
          required={false}
        />
        <Field
          defaultValue={value('rule_threshold', String(rule.threshold_pct ?? 80))}
          inputMode="numeric"
          label={labels.threshold}
          name="rule_threshold"
          required={false}
        />
        <Field
          defaultValue={value('rule_min_answers', String(rule.min_answers ?? 10))}
          hint={labels.minAnswersHint}
          inputMode="numeric"
          label={labels.minAnswers}
          name="rule_min_answers"
          required={false}
        />
      </Fragment>

      <Submit label={labels.save} {...(stored ? {} : { variant: 'primary' as const })} />
    </form>
  );
}
