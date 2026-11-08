'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import Link from 'next/link';
import {
  DYS_FONT,
  READING_FONTS,
  READING_SIZES,
  type ReadingFont,
  type ReadingPreferences,
} from '@/lib/reading';

/**
 * ÉCRAN DE LECTURE — la maquette d'Aïda, écran 2.
 *
 * Retour · « Page 1 sur 3 » · pastilles d'étiquette · titre en Fraunces ·
 * barre d'outils (Écouter / A− / A+ / Police dys) · panneau de texte à
 * interligne large · aide de l'avatar · action corail.
 *
 * COMPOSANT CLIENT, pour trois raisons et trois seulement : la synthèse vocale
 * vit dans le navigateur, les réglages de confort doivent répondre sans aller
 * retour, et la page tournée doit s'afficher immédiatement. Le TEXTE, lui,
 * arrive déjà découpé et déjà traduit par le serveur : rien n'est traduit ni
 * paginé ici.
 *
 * LA VOIX NE SORT PAS DE L'APPAREIL. `SpeechSynthesis` parle avec la voix du
 * système ; aucun fichier audio n'est produit, stocké ni servi, donc aucune
 * donnée de l'enfant ne transite par un tiers. Contrepartie assumée : la
 * qualité dépend de l'appareil. D'où le repli lisible — vitesse réglable, mot
 * surligné — et un message explicite quand l'appareil n'a aucune voix, plutôt
 * qu'un bouton muet.
 *
 * UNE SEULE COULEUR D'ACCENT, et c'est la maquette qui dit laquelle : le corail
 * habille « Passer aux questions », en bas, même sur la première page. Tourner
 * la page est un geste de LECTURE, pas une destination : il reste au contour,
 * juste sous le panneau de texte.
 *
 * Quand la ressource n'a PAS de questions — une leçon, aujourd'hui — il n'y
 * aurait plus d'action principale du tout. Le corail passe alors à « Page
 * suivante », et sur la dernière page à « Retour aux cours » : il y a toujours
 * exactement un bouton qui fait avancer, et jamais deux.
 */

export interface ReadingPage {
  heading: string | null;
  body: string;
  kind: string | null;
}

export interface ReadingLabels {
  back: string;
  pageCounter: string;
  previous: string;
  next: string;
  listen: string;
  stop: string;
  unavailable: string;
  bigger: string;
  biggerLabel: string;
  smaller: string;
  smallerLabel: string;
  dysFont: string;
  dysFontOff: string;
  hint: string;
  toQuestions: string;
  finished: string;
  /** Nom de la zone de texte, pour les lecteurs d'écran. */
  panel: string;
  settings: string;
  textSize: string;
  lineHeight: string;
  letterSpacing: string;
  speed: string;
  font: string;
  fonts: Record<ReadingFont, string>;
  sizes: { small: string; medium: string; large: string; xlarge: string };
  sectionKinds: Record<string, string>;
}

export function ReadingScreen({
  pages,
  initialPage,
  initialPreferences,
  labels,
  chips,
  title,
  backHref,
  hint,
  avatar,
  questions,
  onSavePreferences,
  onPageSeen,
}: {
  pages: ReadingPage[];
  initialPage: number;
  initialPreferences: ReadingPreferences;
  labels: ReadingLabels;
  chips: string[];
  title: string;
  backHref: string;
  /** Aide affichée dans la bulle à côté de l'avatar. */
  hint: string;
  /** L'avatar, rendu côté serveur : il n'a aucun état client. */
  avatar: React.ReactNode;
  /** Formulaire d'accès aux questions, ou `null` quand il n'y en a pas. */
  questions: React.ReactNode | null;
  onSavePreferences: (preferences: ReadingPreferences) => Promise<void>;
  onPageSeen: (page: number) => Promise<void>;
}) {
  const total = Math.max(pages.length, 1);
  const [page, setPage] = useState(Math.min(Math.max(initialPage, 1), total));
  const [preferences, setPreferences] = useState<ReadingPreferences>(initialPreferences);
  const [speaking, setSpeaking] = useState(false);
  const [spokenWord, setSpokenWord] = useState<number | null>(null);
  // `undefined` tant qu'on ne sait pas : le rendu serveur et le premier rendu
  // client doivent coïncider, et `window` n'existe pas au premier.
  const [supported, setSupported] = useState<boolean | undefined>(undefined);
  const announced = useRef<Set<number>>(new Set());

  const current = pages[page - 1];
  const body = current?.body ?? '';

  useEffect(() => {
    setSupported(typeof window !== 'undefined' && 'speechSynthesis' in window);
    return () => {
      if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, []);

  // La page vue est notée EN BASE, une fois par page et par visite. Le compte
  // de pages lues vient de là : un compteur gardé dans le navigateur serait
  // perdu au rechargement, et surtout modifiable.
  useEffect(() => {
    if (announced.current.has(page)) return;
    announced.current.add(page);
    void onPageSeen(page);
  }, [page, onPageSeen]);

  // Le découpage sert au surlignage : on garde les positions pour retrouver le
  // mot à partir de l'index de caractère donné par l'événement `boundary`.
  const words = useMemo(() => body.split(/(\s+)/), [body]);
  const offsets = useMemo(() => {
    const result: number[] = [];
    let cursor = 0;
    for (const word of words) {
      result.push(cursor);
      cursor += word.length;
    }
    return result;
  }, [words]);

  const speak = useCallback(
    (text: string, track: boolean) => {
      if (!supported || text.trim() === '') return;
      window.speechSynthesis.cancel();

      const utterance = new SpeechSynthesisUtterance(text);
      utterance.rate = preferences.rate;

      if (track) {
        utterance.onboundary = (event) => {
          let index = 0;
          for (let i = 0; i < offsets.length; i += 1) {
            const start = offsets[i];
            if (start !== undefined && start <= event.charIndex) index = i;
          }
          setSpokenWord(index);
        };
      }

      utterance.onend = () => {
        setSpeaking(false);
        setSpokenWord(null);
      };
      utterance.onerror = () => {
        setSpeaking(false);
        setSpokenWord(null);
      };

      window.speechSynthesis.speak(utterance);
      setSpeaking(true);
    },
    [offsets, preferences.rate, supported],
  );

  function stop(): void {
    if (!supported) return;
    window.speechSynthesis.cancel();
    setSpeaking(false);
    setSpokenWord(null);
  }

  function update(patch: Partial<ReadingPreferences>): void {
    const next = { ...preferences, ...patch };
    setPreferences(next);
    void onSavePreferences(next);
  }

  function step(direction: 1 | -1): void {
    const index = READING_SIZES.indexOf(preferences.size as (typeof READING_SIZES)[number]);
    // Une taille enregistrée hors échelle (réglage d'une version précédente)
    // ne doit pas bloquer les boutons : on repart du premier cran.
    const from = index < 0 ? 0 : index;
    const target = Math.min(Math.max(from + direction, 0), READING_SIZES.length - 1);
    const size = READING_SIZES[target];
    if (size !== undefined && size !== preferences.size) update({ size });
  }

  function goTo(next: number): void {
    stop();
    setPage(Math.min(Math.max(next, 1), total));
  }

  const dysActive = preferences.font !== 'lexend';
  const isLast = page >= total;

  return (
    <>
      {/* ------------------------------------------------- en-tête */}
      <div className="ol-reading-head">
        <Link className="ol-toolbar__button" href={backHref}>
          {labels.back}
        </Link>
        {/* `aria-live` : tourner la page doit être annoncé, sinon un lecteur
            d'écran ne signale rien et l'enfant ne sait pas où il en est. */}
        <p aria-live="polite" className="ol-page-count">
          {labels.pageCounter.replace('{current}', String(page)).replace('{total}', String(total))}
        </p>
      </div>

      {/* ------------------------------------------------- étiquettes */}
      <div className="ol-chip-row">
        {chips.map((chip) => (
          <span className="ol-chip" key={chip}>
            {chip}
          </span>
        ))}
      </div>

      <h1 className="ol-screen-title">{title}</h1>

      {/* ------------------------------------------------- barre d'outils */}
      <div className="ol-toolbar">
        {supported === false ? (
          <p className="ol-card-meta">{labels.unavailable}</p>
        ) : (
          <button
            className="ol-toolbar__button ol-toolbar__button--accent"
            disabled={supported === undefined}
            onClick={speaking ? stop : () => speak(body, true)}
            type="button"
          >
            {speaking ? labels.stop : labels.listen}
          </button>
        )}

        <button
          aria-label={labels.smallerLabel}
          className="ol-toolbar__button"
          onClick={() => step(-1)}
          type="button"
        >
          {labels.smaller}
        </button>
        <button
          aria-label={labels.biggerLabel}
          className="ol-toolbar__button"
          onClick={() => step(1)}
          type="button"
        >
          {labels.bigger}
        </button>

        {/* Bascule, et non interrupteur caché dans un menu : c'est le geste le
            plus utile de l'écran pour un lecteur dys. `aria-pressed` dit l'état,
            et le libellé change aussi — jamais une information portée par la
            seule couleur. */}
        <button
          aria-pressed={dysActive}
          className="ol-toolbar__button"
          onClick={() => update({ font: dysActive ? 'lexend' : DYS_FONT })}
          type="button"
        >
          {dysActive ? labels.dysFontOff : labels.dysFont}
        </button>
      </div>

      {/* ------------------------------------------------- confort de lecture
          Replié : la maquette met en avant trois gestes (écouter, grossir,
          police). Le reste — interligne, espacement, vitesse — reste accessible,
          mais ne doit pas encombrer l'écran d'un enfant qui vient lire. */}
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
      </details>

      {/* ------------------------------------------------- panneau de texte */}
      <section
        aria-label={labels.panel}
        className="ol-reading-panel ol-reading-pane"
        data-reading-font={preferences.font}
        tabIndex={0}
        style={
          {
            '--ol-reading-size': String(preferences.size),
            '--ol-reading-line': String(preferences.line),
            '--ol-reading-letter': `${preferences.letter}em`,
          } as React.CSSProperties
        }
      >
        {current?.heading ? <h2 className="ol-card-title">{current.heading}</h2> : null}
        {current?.kind && labels.sectionKinds[current.kind] ? (
          <p className="ol-eyebrow">{labels.sectionKinds[current.kind]}</p>
        ) : null}

        {/* Chaque mot est un BOUTON : toucher un mot le fait lire. Un `span`
            avec un gestionnaire de clic ne serait pas atteignable au clavier et
            ne s'annoncerait pas comme actionnable. */}
        <p className="ol-prose">
          {words.map((word, index) =>
            word.trim() === '' ? (
              <span key={`e-${index}`}>{word}</span>
            ) : (
              <button
                className="ol-word"
                data-spoken={index === spokenWord ? 'true' : 'false'}
                key={`w-${index}`}
                onClick={() => speak(word, false)}
                type="button"
              >
                {word}
              </button>
            ),
          )}
        </p>
      </section>

      {/* ------------------------------------------------- aide de l'avatar */}
      <div className="ol-hint-row">
        {avatar}
        <p className="ol-bubble">{hint}</p>
      </div>

      {isLast ? <p className="ol-card-meta">{labels.finished}</p> : null}

      {/* ------------------------------------------------- tourner la page */}
      {total > 1 ? (
        <div className="ol-toolbar">
          {page > 1 ? (
            <button className="ol-toolbar__button" onClick={() => goTo(page - 1)} type="button">
              {labels.previous}
            </button>
          ) : null}

          {!isLast ? (
            <button
              className={
                questions
                  ? 'ol-toolbar__button'
                  : 'ol-button ol-button--accent ol-button--block ol-button--tall'
              }
              onClick={() => goTo(page + 1)}
              type="button"
            >
              {labels.next}
            </button>
          ) : null}
        </div>
      ) : null}

      {/* ------------------------------------------------- l'action principale
          Le bouton corail de la maquette. Présent dès la première page quand la
          ressource a des questions : l'élève qui connaît déjà le texte ne doit
          pas avoir à le feuilleter pour y arriver. */}
      {questions ??
        (isLast ? (
          <Link
            className="ol-button ol-button--accent ol-button--block ol-button--tall"
            href={backHref}
          >
            {labels.back}
          </Link>
        ) : null)}
    </>
  );
}
