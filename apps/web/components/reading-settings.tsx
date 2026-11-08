'use client';

import { useState } from 'react';
import { READING_FONTS, type ReadingFont, type ReadingPreferences } from '@/lib/reading';

/**
 * CONFORT DE LECTURE — l'écran de réglages de l'élève.
 *
 * Ces commandes vivaient dans un panneau dépliable AU MILIEU de l'écran de
 * lecture. Elles en sortent pour deux raisons :
 *
 *   1. elles prenaient la place du texte, qui est la seule chose qu'on vient
 *      chercher sur un écran de lecture ;
 *   2. un réglage de confort se pose UNE fois et se garde. Le remettre sous les
 *      yeux à chaque page suggère qu'il faudrait y revenir.
 *
 * Les trois gestes fréquents — écouter, agrandir, police dys — restent dans la
 * barre d'outils de la lecture, où ils servent vraiment.
 *
 * L'APERÇU EST LE CŒUR DE CET ÉCRAN. Un enfant ne sait pas ce que vaut
 * « interligne 2,2 » : il sait si le texte sous ses yeux se lit mieux. Le
 * réglage s'applique donc au texte d'exemple pendant qu'il le déplace.
 *
 * Composant client parce que l'aperçu doit répondre sans aller-retour. Chaque
 * changement est enregistré tout de suite : il n'y a pas de bouton
 * « Enregistrer », et donc pas de réglage perdu parce qu'on a quitté l'écran.
 */

interface Labels {
  textSize: string;
  lineHeight: string;
  letterSpacing: string;
  speed: string;
  font: string;
  fonts: Record<ReadingFont, string>;
  sizes: { small: string; medium: string; large: string; xlarge: string };
  sample: string;
}

export function ReadingSettings({
  initial,
  labels,
  onSave,
}: {
  initial: ReadingPreferences;
  labels: Labels;
  onSave: (preferences: ReadingPreferences) => Promise<void>;
}) {
  const [preferences, setPreferences] = useState<ReadingPreferences>(initial);

  function update(patch: Partial<ReadingPreferences>): void {
    const next = { ...preferences, ...patch };
    setPreferences(next);
    void onSave(next);
  }

  return (
    <div className="ol-stack">
      <div className="ol-stack ol-stack--tight">
        <div className="ol-field">
          <label htmlFor="reading-size">{labels.textSize}</label>
          <select
            className="ol-input"
            id="reading-size"
            onChange={(event) => update({ size: Number(event.target.value) })}
            value={String(preferences.size)}
          >
            <option value="1">{labels.sizes.small}</option>
            <option value="1.15">{labels.sizes.medium}</option>
            <option value="1.35">{labels.sizes.large}</option>
            <option value="1.6">{labels.sizes.xlarge}</option>
          </select>
        </div>

        <div className="ol-field">
          <label htmlFor="reading-line">{labels.lineHeight}</label>
          <input
            className="ol-input"
            id="reading-line"
            max="2.6"
            min="1.4"
            onChange={(event) => update({ line: Number(event.target.value) })}
            step="0.2"
            type="range"
            value={String(preferences.line)}
          />
        </div>

        <div className="ol-field">
          <label htmlFor="reading-letter">{labels.letterSpacing}</label>
          <input
            className="ol-input"
            id="reading-letter"
            max="0.12"
            min="0"
            onChange={(event) => update({ letter: Number(event.target.value) })}
            step="0.02"
            type="range"
            value={String(preferences.letter)}
          />
        </div>

        <div className="ol-field">
          <label htmlFor="reading-rate">{labels.speed}</label>
          <input
            className="ol-input"
            id="reading-rate"
            max="1.4"
            min="0.5"
            onChange={(event) => update({ rate: Number(event.target.value) })}
            step="0.1"
            type="range"
            value={String(preferences.rate)}
          />
        </div>

        {/* Le libellé de chaque option est le nom de la famille, pris dans
            ui_strings : rien n'est écrit ici. */}
        <div className="ol-field">
          <label htmlFor="reading-font">{labels.font}</label>
          <select
            className="ol-input"
            id="reading-font"
            onChange={(event) => update({ font: event.target.value as ReadingFont })}
            value={preferences.font}
          >
            {READING_FONTS.map((font) => (
              <option key={font} value={font}>
                {labels.fonts[font]}
              </option>
            ))}
          </select>
        </div>
      </div>

      {/* L'aperçu, avec les réglages appliqués en direct. */}
      <section
        className="ol-panel ol-reading-pane"
        data-reading-font={preferences.font}
        style={
          {
            '--ol-reading-size': String(preferences.size),
            '--ol-reading-line': String(preferences.line),
            '--ol-reading-letter': `${preferences.letter}em`,
          } as React.CSSProperties
        }
      >
        <p className="ol-prose">{labels.sample}</p>
      </section>
    </div>
  );
}
