'use client';

import { useEffect, useRef, useState } from 'react';

/**
 * LECTURE CONFORTABLE ET LECTURE À VOIX HAUTE.
 *
 * Composant client, parce que la synthèse vocale vit dans le navigateur. Rien
 * n'est envoyé nulle part : `SpeechSynthesis` parle avec la voix du système.
 * Aucun fichier audio n'est produit, stocké ni servi, donc aucune donnée de
 * l'enfant ne transite par un tiers — c'est la décision prise le 2026-11-06,
 * et c'est aussi ce qui rend cette fonction gratuite et utilisable hors ligne.
 *
 * Contrepartie assumée : la qualité de la voix dépend de l'appareil et ne se
 * contrôle pas. D'où le repli lisible — vitesse réglable, mot surligné — et un
 * message explicite quand l'appareil n'a aucune voix, plutôt qu'un bouton muet.
 *
 * Les réglages de confort sont posés en variables CSS sur le conteneur. Aucune
 * taille n'est écrite dans le composant : les valeurs sont des multiplicateurs,
 * et l'échelle reste dans la feuille de style.
 */

/**
 * Les trois familles proposées. `lexend` est le défaut parce que c'est déjà la
 * police de l'interface : l'enfant qui ne touche à rien lit dans la même, et
 * un changement de police reste un acte volontaire.
 *
 * Aucune des trois n'est présentée comme un remède : il n'existe pas de police
 * qui soigne la dyslexie, les études ne le montrent pas. Ce qui aide, c'est de
 * pouvoir essayer. ADR 0034.
 */
export const READING_FONTS = ['lexend', 'atkinson', 'opendyslexic'] as const;

export type ReadingFont = (typeof READING_FONTS)[number];

export interface ReadingPreferences {
  size: number;
  line: number;
  letter: number;
  rate: number;
  font: ReadingFont;
}

export const DEFAULT_READING_PREFERENCES: ReadingPreferences = {
  size: 1,
  line: 1.8,
  letter: 0,
  rate: 1,
  font: 'lexend',
};

interface Labels {
  settings: string;
  textSize: string;
  lineHeight: string;
  letterSpacing: string;
  speed: string;
  font: string;
  fonts: Record<ReadingFont, string>;
  read: string;
  stop: string;
  unavailable: string;
  save: string;
  sizes: { small: string; medium: string; large: string; xlarge: string };
}

export function ReadingPane({
  body,
  initial,
  labels,
  onSave,
}: {
  body: string;
  initial: ReadingPreferences;
  labels: Labels;
  onSave: (preferences: ReadingPreferences) => Promise<void>;
}) {
  const [preferences, setPreferences] = useState<ReadingPreferences>(initial);
  const [speaking, setSpeaking] = useState(false);
  const [spokenWord, setSpokenWord] = useState<number | null>(null);
  // `undefined` tant qu'on ne sait pas : le rendu serveur et le premier rendu
  // client doivent coïncider, et `window` n'existe pas au premier.
  const [supported, setSupported] = useState<boolean | undefined>(undefined);
  const utteranceRef = useRef<SpeechSynthesisUtterance | null>(null);

  useEffect(() => {
    setSupported(typeof window !== 'undefined' && 'speechSynthesis' in window);
    return () => {
      if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, []);

  // Le découpage sert au surlignage : on garde les positions pour retrouver le
  // mot à partir de l'index de caractère donné par l'événement `boundary`.
  const words = body.split(/(\s+)/);
  const offsets: number[] = [];
  let cursor = 0;
  for (const word of words) {
    offsets.push(cursor);
    cursor += word.length;
  }

  function speak(): void {
    if (!supported) return;
    window.speechSynthesis.cancel();

    const utterance = new SpeechSynthesisUtterance(body);
    utterance.rate = preferences.rate;
    utterance.onboundary = (event) => {
      let index = 0;
      for (let i = 0; i < offsets.length; i += 1) {
        const start = offsets[i];
        if (start !== undefined && start <= event.charIndex) index = i;
      }
      setSpokenWord(index);
    };
    utterance.onend = () => {
      setSpeaking(false);
      setSpokenWord(null);
    };
    utterance.onerror = () => {
      setSpeaking(false);
      setSpokenWord(null);
    };

    utteranceRef.current = utterance;
    window.speechSynthesis.speak(utterance);
    setSpeaking(true);
  }

  function stop(): void {
    if (!supported) return;
    window.speechSynthesis.cancel();
    setSpeaking(false);
    setSpokenWord(null);
  }

  function update(patch: Partial<ReadingPreferences>): void {
    const next = { ...preferences, ...patch };
    setPreferences(next);
    void onSave(next);
  }

  return (
    <div className="ol-stack">
      <details className="ol-card">
        <summary>{labels.settings}</summary>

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

          {/* Police de lecture. Le libellé de chaque option est le nom de la
              famille, pris dans ui_strings : rien n'est écrit ici. */}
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
      </details>

      <div aria-live="polite" className="ol-row">
        {supported === false ? (
          <p className="ol-muted">{labels.unavailable}</p>
        ) : (
          <button
            className="ol-button"
            onClick={speaking ? stop : speak}
            type="button"
            // Tant que la capacité est inconnue (premier rendu), le bouton
            // existe mais n'agit pas : il ne clignote pas d'un rendu à l'autre.
            disabled={supported === undefined}
          >
            {speaking ? labels.stop : labels.read}
          </button>
        )}
      </div>

      <div
        className="ol-reading-pane ol-prose"
        data-reading-font={preferences.font}
        style={
          {
            '--ol-reading-size': String(preferences.size),
            '--ol-reading-line': String(preferences.line),
            '--ol-reading-letter': `${preferences.letter}em`,
          } as React.CSSProperties
        }
      >
        {words.map((word, index) =>
          index === spokenWord ? (
            <mark className="ol-word-spoken" key={`${index}-${word}`}>
              {word}
            </mark>
          ) : (
            <span key={`${index}-${word}`}>{word}</span>
          ),
        )}
      </div>
    </div>
  );
}
