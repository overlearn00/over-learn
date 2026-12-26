'use client';

import { useActionState } from 'react';
import { createLessonAction, updateLessonAction } from '@/app/admin/lecons/actions';
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { ActionStatus, Field, SelectField, Submit, TextArea } from '@/components/ui';
import { lessonSectionSlots, type LessonBody } from '@/lib/admin';
import { EMPTY_FORM_STATE, type Notice } from '@/lib/form-state';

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
 *
 * COMPOSANT CLIENT DEPUIS LA RECETTE DU 11 NOVEMBRE 2026, pour garder ce qui a
 * été tapé quand l'enregistrement est refusé. Une leçon de six sections perdue
 * pour un slug mal formé, c'était une après-midi. Le formulaire marche
 * toujours sans JavaScript : seul le RETOUR des valeurs demande le script, et
 * les emplacements de section restent des emplacements, pas une liste
 * dynamique.
 *
 * Aucun texte ici : les libellés arrivent résolus depuis `ui_strings`.
 */
export interface LessonFormLabels {
  slug: string;
  slugHint: string;
  subject: string;
  level: string;
  heading: string;
  summary: string;
  summaryHint: string;
  sections: string;
  sectionsHint: string;
  /**
   * « n section(s) remplie(s) », déjà résolu.
   *
   * Une fonction ne traverse pas la frontière serveur/client : le pluriel est
   * donc calculé par la page, qui connaît le nombre de sections remplies.
   */
  sectionCount: string;
  sectionHeadings: string[];
  sectionBodies: string[];
  sectionKinds: string[];
  kindOptions: { value: string; label: string }[];
  publishAt: string;
  publishAtHint: string;
  save: string;
  previewTitle: string;
  preview: PreviewLabels;
}

export function LessonForm({
  mode,
  lang,
  labels,
  subjects,
  levels,
  defaults,
  notice,
}: {
  mode: 'create' | 'update';
  lang: 'fr' | 'en';
  labels: LessonFormLabels;
  subjects: { value: string; label: string }[];
  levels: { value: string; label: string }[];
  defaults: {
    id?: string;
    subjectCode: string;
    levelCode: string;
    /** Titre dans la langue éditée. Il vient de `lessons.title`, pas du contenu. */
    heading: string;
    body: LessonBody | null;
    /** Déjà écrite dans le fuseau du compte, prête pour le champ. */
    publishAt: string;
  };
  /**
   * Un message venu de l'adresse (`?ok=`, `?e=`). Il passe par ici pour qu'il
   * n'y ait qu'UNE zone `aria-live` sur l'écran.
   */
  notice?: Notice | undefined;
}) {
  const [state, action] = useActionState(
    mode === 'create' ? createLessonAction : updateLessonAction,
    EMPTY_FORM_STATE,
  );

  const kept = state.values;
  const value = (name: string, stored: string): string => kept[name] ?? stored;
  const revision = state.revision;

  const body = defaults.body;
  const filled = body?.sections.length ?? 0;
  const slots = lessonSectionSlots(filled);
  const formId = 'lesson-form';
  const kindOptions = labels.kindOptions;

  // L'aperçu reflète ces champs-là. La liste est littérale et non calculée :
  // c'est ce qui la rend stable d'un rendu à l'autre côté client.
  const previewFields: PreviewField[] = [
    { name: 'heading', as: 'title' },
    { name: 'summary', as: 'body' },
    { name: 'section_body_1', as: 'body' },
    { name: 'section_body_2', as: 'body' },
    { name: 'section_body_3', as: 'body' },
  ];

  return (
    <div className="ol-stack">
      <form action={action} className="ol-stack" id={formId}>
        <input name="lang" type="hidden" value={lang} />
        {defaults.id ? <input name="id" type="hidden" value={defaults.id} /> : null}

        {/* UNE SEULE zone `aria-live` par écran : le message de l'adresse
            passe par ici plutôt que d'en ouvrir une seconde. */}
        <ActionStatus
          kind={state.message ? 'error' : (notice?.kind ?? 'error')}
          message={state.message ?? notice?.message ?? null}
        />

        {mode === 'create' ? (
          <>
            <Field
              autoComplete="off"
              defaultValue={value('slug', '')}
              hint={labels.slugHint}
              key={`slug-${revision}`}
              label={labels.slug}
              name="slug"
            />
            <SelectField
              defaultValue={value('subject_code', defaults.subjectCode)}
              key={`subject-${revision}`}
              label={labels.subject}
              name="subject_code"
              options={subjects}
            />
            <SelectField
              defaultValue={value('level_code', defaults.levelCode)}
              key={`level-${revision}`}
              label={labels.level}
              name="level_code"
              options={levels}
            />
          </>
        ) : null}

        <Field
          defaultValue={value('heading', defaults.heading)}
          key={`heading-${revision}`}
          label={labels.heading}
          name="heading"
        />

        <TextArea
          defaultValue={value('summary', body?.summary ?? '')}
          hint={labels.summaryHint}
          key={`summary-${revision}`}
          label={labels.summary}
          name="summary"
          rows={3}
        />

        <fieldset className="ol-stack ol-stack--tight">
          <legend>{labels.sections}</legend>
          <p className="ol-hint">{labels.sectionsHint}</p>
          <p className="ol-hint">{labels.sectionCount}</p>

          {Array.from({ length: slots }, (_, index) => {
            const section = body?.sections[index];
            const number = index + 1;
            return (
              <div className="ol-stack ol-stack--tight" key={number}>
                <Field
                  defaultValue={value(`section_heading_${number}`, section?.heading ?? '')}
                  error={state.errors[`section_heading_${number}`]}
                  key={`sh-${number}-${revision}`}
                  label={labels.sectionHeadings[index] ?? String(number)}
                  name={`section_heading_${number}`}
                  required={false}
                />
                <TextArea
                  defaultValue={value(`section_body_${number}`, section?.body ?? '')}
                  error={state.errors[`section_body_${number}`]}
                  key={`sb-${number}-${revision}`}
                  label={labels.sectionBodies[index] ?? String(number)}
                  name={`section_body_${number}`}
                  required={false}
                  rows={5}
                />
                <SelectField
                  defaultValue={value(`section_kind_${number}`, section?.kind ?? '')}
                  key={`sk-${number}-${revision}`}
                  label={labels.sectionKinds[index] ?? String(number)}
                  name={`section_kind_${number}`}
                  options={kindOptions}
                  required={false}
                />
              </div>
            );
          })}
        </fieldset>

        {/* La date de mise en ligne : à la modification, et en français — ce
            n'est pas un texte, c'est une décision de calendrier. */}
        {mode === 'update' && lang === 'fr' ? (
          <Field
            defaultValue={value('publish_at', defaults.publishAt)}
            hint={labels.publishAtHint}
            key={`publish-${revision}`}
            label={labels.publishAt}
            name="publish_at"
            required={false}
            type="datetime-local"
          />
        ) : null}

        <Submit label={labels.save} variant="primary" />
      </form>

      {/* Aperçu à la largeur d'un téléphone, avec les réglages de confort de
          lecture. C'est là que se voit le vrai risque : une section lisible au
          réglage par défaut peut devenir un mur au plus grand — et ce sont
          justement les élèves dys qui l'utilisent. */}
      <section className="ol-card">
        <h2>{labels.previewTitle}</h2>
        <EditorPreview fields={previewFields} formId={formId} labels={labels.preview} />
      </section>
    </div>
  );
}
