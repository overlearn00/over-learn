'use client';

import { useActionState } from 'react';
import { createExerciseAction, updateExerciseAction } from '@/app/admin/exercices/actions';
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { ActionStatus, Field, SelectField, Submit, TextArea } from '@/components/ui';
import { EMPTY_FORM_STATE, type Notice } from '@/lib/form-state';
import { CHOICE_IDS, type ExerciseBody, type ExerciseType } from '@/lib/admin';

/**
 * Formulaire d'exercice, partagé par la création et la modification.
 *
 * Une langue à la fois, choisie par l'URL. Afficher le français et l'anglais
 * côte à côte doublerait la hauteur de l'écran pour une traduction qui, le
 * plus souvent, n'existe pas encore — et rendrait invisible la seule règle qui
 * compte : le français est obligatoire, le reste est un bonus.
 *
 * Les identifiants de proposition (`a` à `f`) ne sont jamais
 * modifiables : ils relient la bonne réponse enregistrée aux étiquettes de
 * toutes les langues. Les laisser changer casserait l'exercice en silence.
 *
 * COMPOSANT CLIENT DEPUIS LA RECETTE DU 11 NOVEMBRE 2026, et pour une seule
 * raison : garder ce qui a été tapé quand l'enregistrement est refusé. Une
 * consigne de quinze lignes repartait à zéro parce qu'une proposition
 * manquait. Le formulaire continue de marcher sans JavaScript — l'envoi part,
 * l'action s'exécute, l'exercice est écrit ou refusé ; seul le RETOUR des
 * valeurs demande le script.
 *
 * Aucun texte ici : les libellés arrivent résolus depuis `ui_strings`, parce
 * qu'un composant client n'a pas de traducteur.
 */
export interface ExerciseFormLabels {
  frRequired: string;
  type: string;
  typeOptions: { value: string; label: string }[];
  subject: string;
  level: string;
  text: string;
  textHint: string;
  textNone: string;
  prompt: string;
  choices: string[];
  choiceHint: string;
  correct: string;
  correctHint: string;
  explanation: string;
  explanationHint: string;
  publishAt: string;
  publishAtHint: string;
  save: string;
  previewTitle: string;
  previewIntro: string;
  preview: PreviewLabels;
}

export function ExerciseForm({
  mode,
  lang,
  labels,
  subjects,
  levels,
  texts,
  defaults,
  notice,
  answer,
  canChangeType,
}: {
  mode: 'create' | 'update';
  lang: 'fr' | 'en';
  labels: ExerciseFormLabels;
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
    /** Un champ par proposition, dans la langue éditée (voir `choiceFields`). */
    choices: string[];
    /** Déjà écrite dans le fuseau du compte, prête pour le champ. */
    publishAt: string;
  };
  answer: string | null;
  /**
   * Un message venu de l'adresse (`?ok=`, `?e=`). Il passe par ici pour qu'il
   * n'y ait qu'UNE zone `aria-live` sur l'écran.
   */
  notice?: Notice | undefined;
  /**
   * Le TYPE est-il encore modifiable ?
   *
   * Il ne l'est qu'à la création tant que la base ne sait pas dire « cet
   * exercice n'a jamais été tenté » : changer `reformulation` en
   * `comprehension` sur une question déjà répondue rendrait les tentatives
   * enregistrées incomparables, et l'équipe ne peut pas lire `attempts`.
   */
  canChangeType?: boolean;
}) {
  const [state, action] = useActionState(
    mode === 'create' ? createExerciseAction : updateExerciseAction,
    EMPTY_FORM_STATE,
  );

  const body = defaults.body;
  const kept = state.values;

  /**
   * La valeur d'un champ : ce qui vient d'être tapé s'il y a eu un refus,
   * sinon ce qui est enregistré. L'ordre compte — l'inverse écraserait la
   * saisie par la base à chaque refus, ce qui est précisément le défaut qu'on
   * répare.
   */
  const value = (name: string, stored: string): string => kept[name] ?? stored;

  // La bonne réponse est désignée par POSITION : le formulaire doit donc
  // retrouver l'index de l'identifiant enregistré, pas l'identifiant lui-même.
  const correctIndex = body?.choices.findIndex((choice) => choice.id === answer) ?? -1;

  // Une bonne réponse qu'on n'a pas pu relire reste À CHOISIR : présélectionner
  // la première la changerait en silence au premier enregistrement.
  const answerUnknown = mode === 'update' && correctIndex < 0;

  const choiceOptions = [
    ...(answerUnknown ? [{ value: '', label: labels.textNone }] : []),
    ...defaults.choices.map((_, index) => ({
      value: CHOICE_IDS[index] ?? String(index),
      label: labels.choices[index] ?? String(index + 1),
    })),
  ];

  // L'aperçu reflète ces champs-là. La liste est littérale et non calculée :
  // c'est ce qui la rend stable d'un rendu à l'autre côté client.
  const previewFields: PreviewField[] = [
    { name: 'prompt', as: 'body' },
    { name: 'choice_0', as: 'choice' },
    { name: 'choice_1', as: 'choice' },
    { name: 'choice_2', as: 'choice' },
    { name: 'choice_3', as: 'choice' },
    { name: 'choice_4', as: 'choice' },
    { name: 'choice_5', as: 'choice' },
  ];

  const formId = 'exercice';
  const showType = mode === 'create' || canChangeType === true;
  // Le classement n'a de sens qu'en français : une traduction ne range pas un
  // exercice, elle traduit des phrases.
  const showFiling = mode === 'create' || lang === 'fr';

  /**
   * `key` sur chaque champ : sans elle, React garde le noeud déjà monté et
   * `defaultValue` ne vaut que pour le premier rendu — les valeurs renvoyées
   * après un refus n'apparaîtraient jamais. Le compteur monte à chaque refus,
   * donc les champs sont recréés avec ce qui a été tapé.
   */
  const revision = state.revision;

  return (
    <>
      <form action={action} className="ol-stack" id={formId}>
        {defaults.id ? <input name="id" type="hidden" value={defaults.id} /> : null}
        <input name="lang" type="hidden" value={lang} />

        {/* UNE SEULE zone `aria-live` par écran : le message de l'adresse
            passe par ici plutôt que d'en ouvrir une seconde. */}
        <ActionStatus
          kind={state.message ? 'error' : (notice?.kind ?? 'error')}
          message={state.message ?? notice?.message ?? null}
        />

        {mode === 'create' || lang === 'fr' ? null : (
          <p className="ol-alert ol-alert--info">{labels.frRequired}</p>
        )}

        {showType ? (
          <SelectField
            defaultValue={value('type', defaults.type)}
            key={`type-${revision}`}
            label={labels.type}
            name="type"
            options={labels.typeOptions}
          />
        ) : (
          /* Le type voyage quand même : l'action en a besoin pour refuser une
             question de compréhension détachée de son texte. */
          <input name="type" type="hidden" value={defaults.type} />
        )}

        {showFiling ? (
          <>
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
            <SelectField
              defaultValue={value('text_id', defaults.textId ?? '')}
              hint={labels.textHint}
              key={`text-${revision}`}
              label={labels.text}
              name="text_id"
              options={[{ value: '', label: labels.textNone }, ...texts]}
              required={false}
            />
          </>
        ) : null}

        <TextArea
          defaultValue={value('prompt', body?.prompt ?? '')}
          key={`prompt-${revision}`}
          label={labels.prompt}
          name="prompt"
          required={lang === 'fr'}
          rows={3}
        />

        {defaults.choices.map((stored, index) => (
          <Field
            defaultValue={value(`choice_${index}`, stored)}
            key={`choice-${index}-${revision}`}
            label={labels.choices[index] ?? String(index + 1)}
            name={`choice_${index}`}
            required={false}
            {...(index === 0 ? { hint: labels.choiceHint } : {})}
          />
        ))}

        {/* La bonne réponse ne se règle qu'en français : elle désigne une
          position, et la déplacer depuis une traduction serait un piège. */}
        {lang === 'fr' ? (
          <SelectField
            defaultValue={value(
              'correct',
              answerUnknown ? '' : (CHOICE_IDS[Math.max(correctIndex, 0)] ?? CHOICE_IDS[0]),
            )}
            hint={labels.correctHint}
            key={`correct-${revision}`}
            label={labels.correct}
            name="correct"
            options={choiceOptions}
          />
        ) : null}

        <TextArea
          defaultValue={value('explanation', body?.explanation ?? '')}
          hint={labels.explanationHint}
          key={`explanation-${revision}`}
          label={labels.explanation}
          name="explanation"
          required={lang === 'fr'}
          rows={3}
        />

        {/*
          LA DATE DE MISE EN LIGNE, enfin réglable (recette du 11 novembre
          2026, n° 11). La colonne existait depuis la phase 1 et aucun écran ne
          l'offrait : préparer une rentrée demandait de venir publier à la
          main le jour même.

          À la modification seulement, et en français seulement : ce n'est pas
          un texte, c'est une décision de calendrier, et elle ne se prend pas
          deux fois par langue. À la création, l'élément naît en brouillon —
          programmer la mise en ligne de quelque chose qui n'est pas encore
          écrit n'aurait pas de sens.
        */}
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

      {/* Hors du formulaire : un bouton de réglage de confort placé DEDANS
        serait envoyé avec l'exercice, et l'aperçu deviendrait une donnée. */}
      <section className="ol-stack ol-stack--tight">
        <h2>{labels.previewTitle}</h2>
        <p className="ol-muted">{labels.previewIntro}</p>
        <EditorPreview fields={previewFields} formId={formId} labels={labels.preview} />
      </section>
    </>
  );
}
