import type { Translator } from '@over-learn/i18n';
import { createExerciseAction, updateExerciseAction } from '@/app/admin/exercices/actions';
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { Field, SelectField, Submit, TextArea } from '@/components/ui';
import {
  CHOICE_IDS,
  EXERCISE_TYPES,
  MAX_CHOICES,
  type EditLang,
  type ExerciseBody,
  type ExerciseType,
} from '@/lib/admin';

/**
 * Formulaire d'exercice, partagé par la création et la modification.
 *
 * Une langue à la fois, choisie par l'URL. Afficher le français et l'anglais
 * côte à côte doublerait la hauteur de l'écran pour une traduction qui, le
 * plus souvent, n'existe pas encore — et rendrait invisible la seule règle qui
 * compte : le français est obligatoire, le reste est un bonus.
 *
 * Les identifiants de proposition (`a`, `b`, `c`, `d`) ne sont jamais
 * modifiables : ils relient la bonne réponse enregistrée aux étiquettes de
 * toutes les langues. Les laisser changer casserait l'exercice en silence.
 */
export function ExerciseForm({
  mode,
  lang,
  t,
  subjects,
  levels,
  texts,
  defaults,
  answer,
}: {
  mode: 'create' | 'update';
  lang: EditLang;
  t: Translator;
  subjects: { value: string; label: string }[];
  levels: { value: string; label: string }[];
  texts: { value: string; label: string }[];
  defaults: {
    id?: string;
    type: ExerciseType;
    subjectCode: string;
    levelCode: string;
    textId: string | null;
    body: ExerciseBody | null;
  };
  answer: string | null;
}) {
  const body = defaults.body;

  // La bonne réponse est désignée par POSITION : le formulaire doit donc
  // retrouver l'index de l'identifiant enregistré, pas l'identifiant lui-même.
  const correctIndex = body?.choices.findIndex((choice) => choice.id === answer) ?? -1;

  const choiceOptions = Array.from({ length: MAX_CHOICES }, (_, index) => ({
    value: CHOICE_IDS[index] ?? String(index),
    label: t('admin.exercise.choice', { n: index + 1 }),
  }));

  // L'aperçu reflète ces champs-là. La liste est littérale et non calculée :
  // c'est ce qui la rend stable d'un rendu à l'autre côté client.
  const previewFields: PreviewField[] = [
    { name: 'prompt', as: 'body' },
    { name: 'choice_0', as: 'choice' },
    { name: 'choice_1', as: 'choice' },
    { name: 'choice_2', as: 'choice' },
    { name: 'choice_3', as: 'choice' },
  ];

  const formId = 'exercice';

  const previewLabels: PreviewLabels = {
    comfort: t('admin.preview.comfort'),
    width: t('admin.preview.width'),
    sizes: {
      small: t('reading.size.small'),
      medium: t('reading.size.medium'),
      large: t('reading.size.large'),
      xlarge: t('reading.size.xlarge'),
    },
  };

  return (
    <>
      <form
        action={mode === 'create' ? createExerciseAction : updateExerciseAction}
        className="ol-stack"
        id={formId}
      >
        {defaults.id ? <input name="id" type="hidden" value={defaults.id} /> : null}
        <input name="lang" type="hidden" value={lang} />

        {mode === 'create' || lang === 'fr' ? null : (
          <p className="ol-alert ol-alert--info">{t('admin.lang.frRequired')}</p>
        )}

        {/* Le type, la matière et le niveau ne se règlent qu'à la création : les
          changer sur un exercice déjà répondu rendrait les tentatives déjà
          enregistrées incomparables. */}
        {mode === 'create' ? (
          <>
            <SelectField
              label={t('admin.exercise.type')}
              name="type"
              options={EXERCISE_TYPES.map((value) => ({
                value,
                label: t(`admin.type.${value}`),
              }))}
            />
            <SelectField label={t('admin.subject')} name="subject_code" options={subjects} />
            <SelectField label={t('admin.level')} name="level_code" options={levels} />
            <SelectField
              hint={t('admin.exercise.text.hint')}
              label={t('admin.exercise.text')}
              name="text_id"
              options={[{ value: '', label: t('admin.exercise.text.none') }, ...texts]}
              required={false}
            />
          </>
        ) : null}

        <TextArea
          defaultValue={body?.prompt ?? ''}
          label={t('admin.exercise.prompt')}
          name="prompt"
          required={lang === 'fr'}
          rows={3}
        />

        {Array.from({ length: MAX_CHOICES }, (_, index) => (
          <Field
            defaultValue={body?.choices[index]?.label ?? ''}
            key={index}
            label={t('admin.exercise.choice', { n: index + 1 })}
            name={`choice_${index}`}
            required={false}
            {...(index === 0 ? { hint: t('admin.exercise.choice.hint') } : {})}
          />
        ))}

        {/* La bonne réponse ne se règle qu'en français : elle désigne une
          position, et la déplacer depuis une traduction serait un piège. */}
        {lang === 'fr' ? (
          <SelectField
            defaultValue={choiceOptions[Math.max(correctIndex, 0)]?.value ?? CHOICE_IDS[0]}
            hint={t('admin.exercise.correct.hint')}
            label={t('admin.exercise.correct')}
            name="correct"
            options={choiceOptions}
          />
        ) : null}

        <TextArea
          defaultValue={body?.explanation ?? ''}
          hint={t('admin.exercise.explanation.hint')}
          label={t('admin.exercise.explanation')}
          name="explanation"
          required={lang === 'fr'}
          rows={3}
        />

        <Submit label={t('common.save')} variant="primary" />
      </form>

      {/* Hors du formulaire : un bouton de réglage de confort placé DEDANS
        serait envoyé avec l'exercice, et l'aperçu deviendrait une donnée. */}
      <section className="ol-stack ol-stack--tight">
        <h2>{t('admin.preview.title')}</h2>
        <p className="ol-muted">{t('admin.preview.intro')}</p>
        <EditorPreview fields={previewFields} formId={formId} labels={previewLabels} />
      </section>
    </>
  );
}
