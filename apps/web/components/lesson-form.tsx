import type { Translator } from '@over-learn/i18n';
import { createLessonAction, updateLessonAction } from '@/app/admin/lecons/actions';
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { Field, SelectField, Submit, TextArea } from '@/components/ui';
import {
  LESSON_SECTION_KINDS,
  lessonSectionSlots,
  type EditLang,
  type LessonBody,
} from '@/lib/admin';

/**
 * FORMULAIRE DE LEÇON, partagé par la création et la modification.
 *
 * Une langue à la fois, choisie par l'URL : afficher le français et l'anglais
 * côte à côte doublerait la hauteur de l'écran pour une traduction qui, le plus
 * souvent, n'existe pas encore — et rendrait invisible la seule règle qui
 * compte, le français est obligatoire (ADR 0025).
 *
 * LES SECTIONS SONT DES EMPLACEMENTS, pas une liste dynamique. Deux de plus que
 * ce qui est rempli, et six au minimum : l'autrice remplit le suivant,
 * enregistre, et deux nouveaux apparaissent. Aucun JavaScript n'est nécessaire,
 * donc le formulaire marche derrière un filtre scolaire et sur un vieil
 * ordinateur — et il reste utilisable au clavier sans effort particulier.
 *
 * UNE SECTION = UNE PAGE à l'écran de l'élève. C'est dit sous le titre de la
 * section, parce que c'est l'information qui change la façon d'écrire.
 */
export function LessonForm({
  mode,
  lang,
  t,
  subjects,
  levels,
  defaults,
}: {
  mode: 'create' | 'update';
  lang: EditLang;
  t: Translator;
  subjects: { value: string; label: string }[];
  levels: { value: string; label: string }[];
  defaults: {
    id?: string;
    subjectCode: string;
    levelCode: string;
    /** Titre dans la langue éditée. Il vient de `lessons.title`, pas du contenu. */
    heading: string;
    body: LessonBody | null;
  };
}) {
  const body = defaults.body;
  const filled = body?.sections.length ?? 0;
  const slots = lessonSectionSlots(filled);
  const formId = 'lesson-form';

  const kindOptions = [
    { value: '', label: t('admin.lesson.section.kind.none') },
    ...LESSON_SECTION_KINDS.map((kind) => ({ value: kind, label: t(`lesson.kind.${kind}`) })),
  ];

  // L'aperçu reflète ces champs-là. La liste est littérale et non calculée :
  // c'est ce qui la rend stable d'un rendu à l'autre côté client.
  const previewFields: PreviewField[] = [
    { name: 'heading', as: 'title' },
    { name: 'summary', as: 'body' },
    { name: 'section_body_1', as: 'body' },
    { name: 'section_body_2', as: 'body' },
    { name: 'section_body_3', as: 'body' },
  ];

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
    <div className="ol-stack">
      <form
        action={mode === 'create' ? createLessonAction : updateLessonAction}
        className="ol-stack"
        id={formId}
      >
        <input name="lang" type="hidden" value={lang} />
        {defaults.id ? <input name="id" type="hidden" value={defaults.id} /> : null}

        {mode === 'create' ? (
          <>
            <Field
              autoComplete="off"
              hint={t('admin.text.slug.hint')}
              label={t('admin.lesson.slug')}
              name="slug"
            />
            <SelectField label={t('admin.subject')} name="subject_code" options={subjects} />
            <SelectField label={t('admin.level')} name="level_code" options={levels} />
          </>
        ) : null}

        <Field defaultValue={defaults.heading} label={t('admin.lesson.heading')} name="heading" />

        <TextArea
          defaultValue={body?.summary ?? ''}
          hint={t('admin.lesson.summary.hint')}
          label={t('admin.lesson.summary')}
          name="summary"
          rows={3}
        />

        <fieldset className="ol-stack ol-stack--tight">
          <legend>{t('admin.lesson.sections')}</legend>
          <p className="ol-hint">{t('admin.lesson.sections.hint')}</p>
          <p className="ol-hint">{t('admin.lesson.section.count', { count: filled })}</p>

          {Array.from({ length: slots }, (_, index) => {
            const section = body?.sections[index];
            const number = index + 1;
            return (
              <div className="ol-stack ol-stack--tight" key={number}>
                <Field
                  defaultValue={section?.heading ?? ''}
                  label={t('admin.lesson.section.heading', { number })}
                  name={`section_heading_${number}`}
                  required={false}
                />
                <TextArea
                  defaultValue={section?.body ?? ''}
                  label={t('admin.lesson.section.body', { number })}
                  name={`section_body_${number}`}
                  required={false}
                  rows={5}
                />
                <SelectField
                  defaultValue={section?.kind ?? ''}
                  label={t('admin.lesson.section.kind', { number })}
                  name={`section_kind_${number}`}
                  options={kindOptions}
                  required={false}
                />
              </div>
            );
          })}
        </fieldset>

        <Submit label={t('common.save')} variant="primary" />
      </form>

      {/* Aperçu à la largeur d'un téléphone, avec les réglages de confort de
          lecture. C'est là que se voit le vrai risque : une section lisible au
          réglage par défaut peut devenir un mur au plus grand — et ce sont
          justement les élèves dys qui l'utilisent. */}
      <section className="ol-card">
        <h2>{t('admin.preview.title')}</h2>
        <EditorPreview fields={previewFields} formId={formId} labels={previewLabels} />
      </section>
    </div>
  );
}
