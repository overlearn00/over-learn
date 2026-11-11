'use client';

import { useActionState } from 'react';
import { createTextAction, updateTextAction } from '@/app/admin/textes/actions';
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { ActionStatus, Field, SelectField, Submit, TextArea } from '@/components/ui';
import { EMPTY_FORM_STATE, type Notice } from '@/lib/form-state';

/**
 * FORMULAIRE DE TEXTE DE LECTURE, partagé par la création et la modification.
 *
 * Composant client pour une seule raison : garder ce qui a été tapé quand
 * l'enregistrement est refusé (recette du 11 novembre 2026, n° 4). Un texte de
 * lecture fait vingt lignes ; les perdre pour un slug mal formé était le pire
 * des cas relevés. Le formulaire marche toujours sans JavaScript — seul le
 * retour des valeurs demande le script.
 *
 * LE SLUG N'EST MODIFIABLE QU'EN BROUILLON (n° 5). Il entre dans l'adresse
 * publique : le changer sur un texte publié casserait les liens déjà
 * partagés. Un brouillon, lui, n'a été lu par personne. La règle est relue en
 * base par l'action — ce composant ne fait que ne pas proposer le champ.
 *
 * Aucun texte ici : les libellés arrivent résolus depuis `ui_strings`.
 */
export interface TextFormLabels {
  slug: string;
  slugHint: string;
  subject: string;
  level: string;
  theme: string;
  media: string;
  mediaHint: string;
  mediaNone: string;
  heading: string;
  body: string;
  publishAt: string;
  publishAtHint: string;
  save: string;
  previewTitle: string;
  previewIntro: string;
  preview: PreviewLabels;
}

export function TextForm({
  mode,
  lang,
  labels,
  subjects,
  levels,
  themes,
  media,
  defaults,
  notice,
  canChangeSlug = false,
}: {
  mode: 'create' | 'update';
  lang: 'fr' | 'en';
  labels: TextFormLabels;
  subjects: { value: string; label: string }[];
  levels: { value: string; label: string }[];
  themes: { value: string; label: string }[];
  /** Vide à la création : une image se choisit sur la fiche, pas avant elle. */
  media: { value: string; label: string }[];
  defaults: {
    id?: string;
    slug: string;
    subjectCode: string;
    levelCode: string;
    themeSlug: string;
    mediaId: string | null;
    heading: string;
    body: string;
    /** Déjà écrite dans le fuseau du compte, prête pour le champ. */
    publishAt: string;
  };
  canChangeSlug?: boolean;
  /**
   * Un message venu de l'adresse (`?ok=`, `?e=`). Il passe par ici pour qu'il
   * n'y ait qu'UNE zone `aria-live` sur l'écran.
   */
  notice?: Notice | undefined;
}) {
  const [state, action] = useActionState(
    mode === 'create' ? createTextAction : updateTextAction,
    EMPTY_FORM_STATE,
  );

  const kept = state.values;
  const value = (name: string, stored: string): string => kept[name] ?? stored;
  const revision = state.revision;

  const formId = 'texte';
  const french = lang === 'fr';
  const showSlug = mode === 'create' || canChangeSlug;

  const previewFields: PreviewField[] = [
    { name: 'heading', as: 'title' },
    { name: 'body', as: 'body' },
  ];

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

        {/* Le slug, la matière et le niveau ne se règlent qu'en français : une
            traduction traduit des phrases, elle ne range pas un texte. */}
        {french && showSlug ? (
          <Field
            autoComplete="off"
            defaultValue={value('slug', defaults.slug)}
            hint={labels.slugHint}
            key={`slug-${revision}`}
            label={labels.slug}
            name="slug"
          />
        ) : null}

        {french ? (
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
            {/* Le thème n'est pas traduisible : c'est une clé de référentiel. */}
            <SelectField
              defaultValue={value('theme_slug', defaults.themeSlug)}
              key={`theme-${revision}`}
              label={labels.theme}
              name="theme_slug"
              options={themes}
            />
          </>
        ) : null}

        {/* L'image n'est pas un champ traduisible : une illustration ne change
            pas avec la langue, seul son texte de remplacement le fait — et
            celui-là se règle sur la fiche de l'image. */}
        {french && mode === 'update' ? (
          <SelectField
            defaultValue={value('media_id', defaults.mediaId ?? '')}
            hint={labels.mediaHint}
            key={`media-${revision}`}
            label={labels.media}
            name="media_id"
            options={[{ value: '', label: labels.mediaNone }, ...media]}
            required={false}
          />
        ) : null}

        <Field
          defaultValue={value('heading', defaults.heading)}
          key={`heading-${revision}`}
          label={labels.heading}
          name="heading"
          required={french}
        />
        <TextArea
          defaultValue={value('body', defaults.body)}
          key={`body-${revision}`}
          label={labels.body}
          name="body"
          required={french}
          rows={12}
        />
        {/* La date de mise en ligne : à la modification, et en français — ce
            n'est pas un texte, c'est une décision de calendrier. */}
        {mode === 'update' && french ? (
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

      <section className="ol-stack ol-stack--tight">
        <h2>{labels.previewTitle}</h2>
        <p className="ol-muted">{labels.previewIntro}</p>
        <EditorPreview fields={previewFields} formId={formId} labels={labels.preview} />
      </section>
    </>
  );
}
