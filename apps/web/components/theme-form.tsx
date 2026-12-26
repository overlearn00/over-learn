'use client';

import { Fragment } from 'react';
import { createThemeAction, updateThemeAction } from '@/app/admin/themes/actions';
import { ActionStatus, Checkbox, Field, Submit, TextArea } from '@/components/ui';
import type { Notice } from '@/lib/form-state';
import { useKeptForm } from '@/lib/use-kept-form';

export interface ThemeFormLabels {
  slug: string;
  label: string;
  description: string;
  order: string;
  active: string;
  save: string;
}

/** Un thème, à créer (`stored` absent) ou à modifier. */
export function ThemeForm({
  stored,
  labels,
  notice,
}: {
  stored?: {
    slug: string;
    label: string;
    description: string;
    sortOrder: number;
    isActive: boolean;
  };
  labels: ThemeFormLabels;
  /** Le message de l'adresse : il n'y a qu'UNE zone `aria-live` par écran. */
  notice?: Notice | undefined;
}) {
  const { state, action, value, checked } = useKeptForm(
    stored ? updateThemeAction : createThemeAction,
  );

  return (
    <form action={action} className="ol-stack ol-stack--tight">
      {stored ? <input name="slug" type="hidden" value={stored.slug} /> : null}
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      <Fragment key={state.revision}>
        {stored ? null : (
          <Field
            autoComplete="off"
            defaultValue={value('slug', '')}
            label={labels.slug}
            name="slug"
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
          required={false}
          rows={2}
        />
        <Field
          defaultValue={value('sort_order', String(stored?.sortOrder ?? 0))}
          inputMode="numeric"
          label={labels.order}
          name="sort_order"
        />
        {stored ? (
          <Checkbox
            defaultChecked={checked('is_active', stored.isActive)}
            label={labels.active}
            name="is_active"
          />
        ) : null}
      </Fragment>

      <Submit label={labels.save} {...(stored ? {} : { variant: 'primary' as const })} />
    </form>
  );
}
