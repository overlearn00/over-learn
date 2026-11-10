'use client';

import { useState } from 'react';
import { Icon } from '@/components/icon';

/**
 * LA QUESTION JOUABLE DE LA PAGE D'ACCUEIL.
 *
 * C'est la seule façon honnête d'expliquer la mécanique du produit : la
 * décrire prend un paragraphe que personne ne lit, la faire essayer prend dix
 * secondes. Un visiteur qui a cherché la bonne reformulation a compris ce que
 * fait Over'learn.
 *
 * TROIS CHOSES QU'ELLE NE FAIT PAS, et c'est voulu :
 *
 *  1. elle n'écrit rien. Pas de compte, pas de tentative enregistrée, pas de
 *     cookie. C'est une démonstration, et la page le dit sous la question ;
 *  2. elle ne note pas. Un visiteur n'est pas un élève, son score n'intéresse
 *     personne — ce qu'on lui montre, c'est que L'EXPLICATION ARRIVE, juste ou
 *     faux, ce qui est la promesse du produit ;
 *  3. elle ne passe par aucune règle métier. La bonne réponse est connue ici
 *     parce que c'est un TEXTE de démonstration, pas un exercice de la
 *     bibliothèque. Les vrais exercices gardent leur réponse en base, dans une
 *     colonne que le client n'a pas le droit de lire.
 *
 * Tous les libellés arrivent en propriétés : ce composant est rendu côté
 * navigateur, et le traducteur ne traverse pas cette frontière.
 */

export interface SampleChoice {
  id: string;
  label: string;
}

export function SampleQuestion({
  prompt,
  choices,
  correctId,
  labels,
}: {
  prompt: string;
  choices: SampleChoice[];
  correctId: string;
  labels: {
    legend: string;
    submit: string;
    correct: string;
    wrong: string;
    explanationTitle: string;
    explanation: string;
    again: string;
  };
}) {
  const [picked, setPicked] = useState<string | null>(null);
  const [answered, setAnswered] = useState(false);

  const isCorrect = picked === correctId;

  if (answered) {
    return (
      <div className="ol-stack ol-stack--tight">
        <p className="ol-prose">{prompt}</p>

        <p aria-live="polite" className={`ol-alert ol-alert--${isCorrect ? 'success' : 'error'}`}>
          {isCorrect ? labels.correct : labels.wrong}
        </p>

        {/* L'explication arrive dans les deux cas. C'est tout le propos. */}
        <h3 className="ol-card-title">{labels.explanationTitle}</h3>
        <p className="ol-prose">{labels.explanation}</p>

        <p>
          <button
            className="ol-button"
            onClick={() => {
              setAnswered(false);
              setPicked(null);
            }}
            type="button"
          >
            <Icon name="done" />
            {labels.again}
          </button>
        </p>
      </div>
    );
  }

  return (
    <form
      className="ol-stack ol-stack--tight"
      onSubmit={(event) => {
        event.preventDefault();
        if (picked) setAnswered(true);
      }}
    >
      <p className="ol-prose">{prompt}</p>

      <fieldset className="ol-stack ol-stack--tight">
        <legend className="ol-muted">{labels.legend}</legend>
        {choices.map((choice) => (
          <label className="ol-choice" htmlFor={`sample-${choice.id}`} key={choice.id}>
            <input
              checked={picked === choice.id}
              id={`sample-${choice.id}`}
              name="sample"
              onChange={() => setPicked(choice.id)}
              type="radio"
              value={choice.id}
            />
            <span>{choice.label}</span>
          </label>
        ))}
      </fieldset>

      <p>
        <button className="ol-button ol-button--primary" disabled={picked === null} type="submit">
          {labels.submit}
        </button>
      </p>
    </form>
  );
}
