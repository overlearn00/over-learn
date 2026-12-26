'use client';

import { Fragment } from 'react';
import { updateSubjectAction } from '@/app/admin/matieres/actions';
import { ActionStatus, Checkbox, Field, Submit } from '@/components/ui';
import type { Notice } from '@/lib/form-state';
import { useKeptForm } from '@/lib/use-kept-form';

export interface SubjectFormLabels {
  label: string;
  shortLabel: string;
  shortLabelHint: string;
  order: string;
  active: string;
  save: string;
}

/** Une matière. Les libellés arrivent résolus : un composant client n'a pas de traducteur. */
export function SubjectForm({
  stored,
  labels,
  notice,
}: {
  stored: {
    code: string;
    label: string;
    shortLabel: string;
    sortOrder: number;
    isActive: boolean;
  };
  labels: SubjectFormLabels;
  /** Le message de l'adresse : il n'y a qu'UNE zone `aria-live` par écran. */
  notice?: Notice | undefined;
}) {
  const { state, action, value, checked } = useKeptForm(updateSubjectAction);

  return (
    <form action={action} className="ol-stack ol-stack--tight">
      <input name="code" type="hidden" value={stored.code} />
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      <Fragment key={state.revision}>
        <Field defaultValue={value('label', stored.label)} label={labels.label} name="label" />
        <Field
          defaultValue={value('short_label', stored.shortLabel)}
          hint={labels.shortLabelHint}
          label={labels.shortLabel}
          name="short_label"
          required={false}
        />
        <Field
          defaultValue={value('sort_order', String(stored.sortOrder))}
          inputMode="numeric"
          label={labels.order}
          name="sort_order"
        />
        <Checkbox
          defaultChecked={checked('is_active', stored.isActive)}
          label={labels.active}
          name="is_active"
        />
      </Fragment>

      <Submit label={labels.save} />
    </form>
  );
}
