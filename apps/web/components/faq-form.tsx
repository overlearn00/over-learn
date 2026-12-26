'use client';

import { Fragment } from 'react';
import { saveFaqItemAction } from '@/app/admin/faq/actions';
import { ActionStatus, Field, Submit, TextArea } from '@/components/ui';
import type { Notice } from '@/lib/form-state';
import { useKeptForm } from '@/lib/use-kept-form';

export interface FaqFormLabels {
  questionFr: string;
  answerFr: string;
  questionEn: string;
  answerEn: string;
  save: string;
}

/** Une question fréquente, à créer (`stored` absent) ou à modifier. */
export function FaqForm({
  stored,
  labels,
  notice,
}: {
  stored?: { id: string; question: Record<string, string>; answer: Record<string, string> };
  labels: FaqFormLabels;
  /** Le message de l'adresse : il n'y a qu'UNE zone `aria-live` par écran. */
  notice?: Notice | undefined;
}) {
  const { state, action, value } = useKeptForm(saveFaqItemAction);

  return (
    <form action={action} className="ol-stack ol-stack--tight">
      <input name="id" type="hidden" value={stored?.id ?? ''} />
      <ActionStatus
        kind={state.message ? 'error' : (notice?.kind ?? 'error')}
        message={state.message ?? notice?.message ?? null}
      />

      <Fragment key={state.revision}>
        <Field
          defaultValue={value('question_fr', stored?.question.fr ?? '')}
          label={labels.questionFr}
          name="question_fr"
        />
        <TextArea
          defaultValue={value('answer_fr', stored?.answer.fr ?? '')}
          label={labels.answerFr}
          name="answer_fr"
          rows={4}
        />
        <Field
          defaultValue={value('question_en', stored?.question.en ?? '')}
          label={labels.questionEn}
          name="question_en"
          required={false}
        />
        <TextArea
          defaultValue={value('answer_en', stored?.answer.en ?? '')}
          label={labels.answerEn}
          name="answer_en"
          required={false}
          rows={4}
        />
      </Fragment>

      <Submit label={labels.save} variant="primary" />
    </form>
  );
}
