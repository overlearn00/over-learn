import type { Json } from '@over-learn/db';
import type { Translator } from '@over-learn/i18n';
import { Checkbox, Field, SelectField } from '@/components/ui';
import { RULE_KINDS } from '@/lib/pilotage';

/**
 * Les champs d'une règle de badge.
 *
 * Tous les champs des trois formes sont affichés ensemble, et le type choisi
 * décide de ceux qui sont LUS. Sans JavaScript, c'est la seule façon de rester
 * honnête : masquer des champs avec du CSS les laisserait dans le formulaire,
 * et les afficher par étapes demanderait une page de plus pour chaque type.
 *
 * Les aides disent lesquels comptent pour quel type. C'est moins élégant qu'un
 * formulaire qui se réorganise, et cela marche sur un téléphone derrière un
 * filtre scolaire.
 */
export function BadgeRuleFields({
  rule,
  subjects,
  t,
}: {
  rule: Json | null;
  subjects: { value: string; label: string }[];
  t: Translator;
}) {
  const parsed = (rule as Record<string, unknown> | null) ?? {};
  const kind = typeof parsed.type === 'string' ? parsed.type : 'correct_answers';

  return (
    <>
      <SelectField
        defaultValue={kind}
        label={t('admin.badge.rule')}
        name="rule_kind"
        options={RULE_KINDS.map((value) => ({ value, label: t(`admin.badge.rule.${value}`) }))}
      />

      <Field
        defaultValue={String(parsed.count ?? 1)}
        inputMode="numeric"
        label={t('admin.badge.rule.count')}
        name="rule_count"
        required={false}
      />

      <Checkbox
        defaultChecked={parsed.without_hints === true}
        label={t('admin.badge.rule.withoutHints')}
        name="rule_without_hints"
      />

      <SelectField
        defaultValue={String(parsed.subject_code ?? '')}
        label={t('admin.badge.rule.subject')}
        name="rule_subject"
        options={[{ value: '', label: t('admin.badge.rule.subject.any') }, ...subjects]}
        required={false}
      />

      <Field
        defaultValue={String(parsed.threshold_pct ?? 80)}
        inputMode="numeric"
        label={t('admin.badge.rule.threshold')}
        name="rule_threshold"
        required={false}
      />

      <Field
        defaultValue={String(parsed.min_answers ?? 10)}
        hint={t('admin.badge.rule.minAnswers.hint')}
        inputMode="numeric"
        label={t('admin.badge.rule.minAnswers')}
        name="rule_min_answers"
        required={false}
      />
    </>
  );
}
