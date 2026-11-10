'use client';

import { useEffect, useState } from 'react';

/**
 * LES CARTES DE RÉPONSE D'UN EXERCICE.
 *
 * Trois choses que ce composant ajoute à un groupe de boutons radio, et
 * pourquoi chacune :
 *
 *  1. DES CIBLES PLUS GRANDES. La charte fixe 44 px comme plancher ; ces
 *     cartes montent à la hauteur d'un bouton haut (52 px) et occupent toute
 *     la largeur. Un doigt d'enfant de huit ans ne vise pas un rond de 20 px,
 *     et une réponse cochée par erreur est comptée comme une erreur.
 *
 *  2. UN NUMÉRO VISIBLE, qui est aussi son raccourci clavier. Taper « 2 »
 *     choisit la deuxième réponse. Le numéro est affiché parce qu'un raccourci
 *     qu'on ne voit pas n'existe pas — et parce qu'un chiffre n'a pas besoin
 *     d'être traduit.
 *
 *  3. L'ÉTAT COCHÉ EST PORTÉ PAR LA BORDURE ET PAR LE NUMÉRO, jamais par la
 *     couleur seule : le bouton radio reste présent et coché pour le lecteur
 *     d'écran, et un élève daltonien voit l'épaisseur changer.
 *
 * Ce qu'il ne fait PAS : décider si la réponse est juste. La bonne réponse
 * n'est pas lisible par un client — le privilège `select` ne lui est pas donné
 * sur cette colonne. Elle est jugée en base, par `record_attempt`.
 */

export interface AnswerChoice {
  id: string;
  label: string;
}

export function AnswerCards({
  choices,
  name,
  legend,
}: {
  choices: AnswerChoice[];
  /** Nom du champ attendu par l'action serveur. */
  name: string;
  legend: string;
}) {
  const [picked, setPicked] = useState<string | null>(null);

  useEffect(() => {
    function onKey(event: KeyboardEvent) {
      // Jamais pendant une saisie, et jamais en concurrence avec un raccourci
      // du navigateur (Ctrl+1 change d'onglet).
      if (event.ctrlKey || event.metaKey || event.altKey) return;
      const target = event.target as HTMLElement | null;
      const tag = target?.tagName.toLowerCase();
      if (tag === 'input' || tag === 'textarea' || tag === 'select') return;

      const index = Number(event.key) - 1;
      if (!Number.isInteger(index) || index < 0 || index >= choices.length) return;

      event.preventDefault();
      setPicked(choices[index]!.id);
    }

    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [choices]);

  return (
    <fieldset className="ol-answers">
      <legend className="ol-muted">{legend}</legend>
      {choices.map((choice, index) => (
        <label className="ol-answer" htmlFor={`choice-${choice.id}`} key={choice.id}>
          <input
            checked={picked === choice.id}
            className="ol-answer__input"
            id={`choice-${choice.id}`}
            name={name}
            onChange={() => setPicked(choice.id)}
            type="radio"
            value={choice.id}
          />
          {/* Décoratif : l'ordre est déjà celui du document, et le lecteur
              d'écran annonce « 2 sur 4 » tout seul. Le chiffre est là pour
              l'oeil et pour le clavier. */}
          <span aria-hidden="true" className="ol-answer__key">
            {index + 1}
          </span>
          <span className="ol-answer__label">{choice.label}</span>
        </label>
      ))}
    </fieldset>
  );
}
