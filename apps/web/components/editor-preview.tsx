'use client';

import { useEffect, useState } from 'react';

/**
 * APERÇU À LA TAILLE D'UN TÉLÉPHONE, mis à jour en direct.
 *
 * POURQUOI. Aïda écrit sur un ordinateur, dans un champ large. Les enfants
 * lisent sur un téléphone. Un paragraphe qui tient en quatre lignes à l'écran
 * d'édition en fait quatorze sur un écran de trois cent soixante-quinze
 * pixels, et une consigne qui semblait courte devient un mur. Sans aperçu, la
 * seule façon de le découvrir est de publier.
 *
 * L'aperçu applique aussi les RÉGLAGES DE CONFORT DE LECTURE que l'enfant peut
 * choisir — taille, interligne, espacement des lettres. C'est là que se voit
 * le vrai risque : un texte lisible au réglage par défaut peut devenir
 * illisible au plus grand, et ce sont justement les enfants dys qui l'utilisent.
 *
 * COMMENT, sans transformer le formulaire en composant client. Le formulaire
 * reste rendu côté serveur et continue de marcher sans JavaScript. Ce
 * composant s'accroche à lui par son identifiant et écoute `input` : il ne
 * contrôle aucun champ, ne remplace aucune valeur, et son absence ne change
 * rien à l'enregistrement. L'aperçu est un bonus, pas une dépendance.
 */

/**
 * Les libellés sont passés en TEXTE, pas sous forme de traducteur.
 *
 * Un `Translator` est une fonction, et une fonction ne traverse pas la
 * frontière serveur → client : React refuse de la sérialiser. C'est une bonne
 * contrainte — elle oblige à décider côté serveur quels textes ce composant a
 * besoin de connaître, au lieu de lui donner accès à tous.
 */
export interface PreviewLabels {
  comfort: string;
  width: string;
  sizes: { small: string; medium: string; large: string; xlarge: string };
}

export interface PreviewField {
  /** Nom du champ du formulaire à refléter. */
  name: string;
  /** Rôle dans l'aperçu : un titre, un paragraphe, ou une proposition de réponse. */
  as: 'title' | 'body' | 'choice';
}

/** Les trois réglages de confort, avec les mêmes valeurs que l'écran de lecture. */
const COMFORT = [
  { key: 'small', size: 0.9, line: 1.5, letter: 0 },
  { key: 'medium', size: 1, line: 1.6, letter: 0 },
  { key: 'large', size: 1.25, line: 1.9, letter: 0.02 },
  { key: 'xlarge', size: 1.5, line: 2.1, letter: 0.04 },
] as const;

type ComfortKey = (typeof COMFORT)[number]['key'];

export function EditorPreview({
  formId,
  fields,
  labels,
}: {
  formId: string;
  fields: PreviewField[];
  labels: PreviewLabels;
}) {
  const [values, setValues] = useState<Record<string, string>>({});
  const [comfort, setComfort] = useState<ComfortKey>('medium');

  useEffect(() => {
    const form = document.getElementById(formId);
    if (!(form instanceof HTMLFormElement)) return;

    const read = (): void => {
      const next: Record<string, string> = {};
      for (const field of fields) {
        const element = form.elements.namedItem(field.name);
        if (element instanceof HTMLInputElement || element instanceof HTMLTextAreaElement) {
          next[field.name] = element.value;
        }
      }
      setValues(next);
    };

    read();
    form.addEventListener('input', read);
    return () => form.removeEventListener('input', read);
    // `fields` est une liste littérale, stable à chaque rendu de la page.
  }, [formId, fields]);

  const settings = COMFORT.find((option) => option.key === comfort) ?? COMFORT[0];
  const choices = fields.filter((field) => field.as === 'choice');

  return (
    <div className="ol-stack ol-stack--tight">
      <fieldset className="ol-stack ol-stack--tight">
        <legend>{labels.comfort}</legend>
        <div className="ol-row">
          {COMFORT.map((option) => (
            <button
              aria-pressed={option.key === comfort}
              className={option.key === comfort ? 'ol-button ol-button--primary' : 'ol-button'}
              key={option.key}
              onClick={() => setComfort(option.key)}
              type="button"
            >
              {labels.sizes[option.key]}
            </button>
          ))}
        </div>
      </fieldset>

      <p className="ol-hint">{labels.width}</p>

      <div
        className="ol-preview"
        style={
          {
            '--ol-reading-size': String(settings.size),
            '--ol-reading-line': String(settings.line),
            '--ol-reading-letter': `${settings.letter}em`,
          } as React.CSSProperties
        }
      >
        <div className="ol-reading-pane ol-prose">
          {fields
            .filter((field) => field.as === 'title')
            .map((field) => (
              <h3 key={field.name}>{values[field.name] ?? ''}</h3>
            ))}

          {fields
            .filter((field) => field.as === 'body')
            .map((field) => (
              <p className="ol-reading" key={field.name}>
                {values[field.name] ?? ''}
              </p>
            ))}

          {choices.length > 0 ? (
            <ul className="ol-list">
              {choices.map((field) =>
                (values[field.name] ?? '').trim().length > 0 ? (
                  <li className="ol-choice-text" key={field.name}>
                    {values[field.name]}
                  </li>
                ) : null,
              )}
            </ul>
          ) : null}
        </div>
      </div>
    </div>
  );
}
