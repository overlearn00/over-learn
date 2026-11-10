'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import Link from 'next/link';
import { DYS_FONT, READING_SIZES, type ReadingPreferences } from '@/lib/reading';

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
 * juste sous le panneau de texte. « Écouter » est au contour lui aussi depuis la
 * revue de la phase D : deux aplats coraux sur le même écran, c'est deux fois
 * aucun.
 *
 * Quand la ressource n'a PAS de questions — une leçon, aujourd'hui — il n'y
 * aurait plus d'action principale du tout. Le corail passe alors à « Page
 * suivante », et sur la dernière page à « Retour aux cours » : il y a toujours
 * exactement un bouton qui fait avancer, et jamais deux.
 *
 * LE TEXTE EST UN SEUL ARRÊT DE TABULATION (revue de la phase D). Chaque mot
 * reste un bouton — toucher un mot le fait lire — mais un seul est atteignable
 * par Tab ; les flèches passent d'un mot à l'autre, Entrée ou Espace lit celui
 * qui a le focus. Avant, une page de cent cinquante mots demandait cent
 * cinquante Tab pour atteindre le bouton d'action : au clavier, l'écran était
 * inutilisable.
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
  /** Le chevron lui-même : il vient de `ui_strings` pour pouvoir se retourner. */
  previousGlyph: string;
  next: string;
  nextGlyph: string;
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
  /** Comment se déplacer dans le texte au clavier. */
  wordsHelp: string;
  sectionKinds: Record<string, string>;
}

/** Ce que la voix du système est en train de lire. */
type Speaking = 'page' | 'word' | null;

/**
 * Découpage en mots.
 *
 * Les espaces INSÉCABLES n'en font pas partie : la typographie française pose
 * une fine insécable devant « ? » et devant « » », et couper dessus ferait de
 * la ponctuation un mot à traverser à la flèche. « rayon fruits ? » reste deux
 * mots, et le groupe capturant garde les blancs pour les réafficher.
 */
const SEPARATOR = /([^\S\u00a0\u202f]+)/u;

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
  const [speaking, setSpeaking] = useState<Speaking>(null);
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

  /*
    Le découpage sert au surlignage et à la navigation au clavier.

    Le séparateur EXCLUT les espaces insécables (U+00A0) et les espaces fines
    insécables (U+202F) : la typographie française pose une fine devant « ? » et
    devant « » », et couper dessus ferait de la ponctuation un mot à part, qu'il
    faudrait traverser à la flèche. « rayon fruits ? » reste donc deux mots.
  */
  const words = useMemo(() => body.split(SEPARATOR), [body]);
  const offsets = useMemo(() => {
    const result: number[] = [];
    let cursor = 0;
    for (const word of words) {
      result.push(cursor);
      cursor += word.length;
    }
    return result;
  }, [words]);

  /**
   * Les vrais mots, et leur rang.
   *
   * `positionOf` évite de rechercher le rang d'un mot à chaque rendu : sur une
   * page de cent cinquante mots, une recherche par mot ferait vingt mille
   * comparaisons pour afficher un paragraphe.
   */
  const { wordCount, positionOf } = useMemo(() => {
    const ranks = new Map<number, number>();
    let rank = 0;
    words.forEach((word, index) => {
      if (word.trim() === '') return;
      ranks.set(index, rank);
      rank += 1;
    });
    return { wordCount: rank, positionOf: ranks };
  }, [words]);

  // Roving tabindex : UN seul mot atteignable par Tab, les flèches déplacent le
  // focus. L'index repart à zéro quand la page change — sinon le focus
  // désignerait le vingtième mot d'une page qui en a trois.
  const [activeWord, setActiveWord] = useState(0);
  const wordRefs = useRef<(HTMLButtonElement | null)[]>([]);

  useEffect(() => {
    setActiveWord(0);
    wordRefs.current = [];
  }, [page]);

  const speak = useCallback(
    (text: string, mode: 'page' | 'word') => {
      if (!supported || text.trim() === '') return;
      window.speechSynthesis.cancel();

      const utterance = new SpeechSynthesisUtterance(text);
      utterance.rate = preferences.rate;

      if (mode === 'page') {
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
        setSpeaking(null);
        setSpokenWord(null);
      };
      utterance.onerror = () => {
        setSpeaking(null);
        setSpokenWord(null);
      };

      window.speechSynthesis.speak(utterance);
      setSpeaking(mode);
    },
    [offsets, preferences.rate, supported],
  );

  /**
   * Lire UN mot.
   *
   * Ce que cela ne fait pas, depuis la revue de la phase D : changer le bouton
   * d'« Écouter » en « Arrêter la lecture ». Toucher un mot n'est pas démarrer
   * la lecture de la page, et laisser la commande principale annoncer le
   * contraire trompait sur ce qui allait s'arrêter.
   */
  const speakWord = useCallback(
    (index: number, word: string) => {
      setSpokenWord(index);
      speak(word, 'word');
    },
    [speak],
  );

  function stop(): void {
    if (!supported) return;
    window.speechSynthesis.cancel();
    setSpeaking(null);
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

  /** Déplace le focus d'un mot à l'autre, sens d'écriture compris. */
  function moveWord(event: React.KeyboardEvent<HTMLParagraphElement>): void {
    const keys = ['ArrowRight', 'ArrowLeft', 'ArrowDown', 'ArrowUp', 'Home', 'End'];
    if (!keys.includes(event.key)) return;

    const rtl = event.currentTarget.ownerDocument.documentElement.dir === 'rtl';
    const last = wordCount - 1;
    if (last < 0) return;

    let target: number;
    if (event.key === 'Home') target = 0;
    else if (event.key === 'End') target = last;
    else {
      // En arabe, la flèche droite recule : le sens d'écriture décide, pas la
      // géométrie du clavier.
      const forward = event.key === 'ArrowDown' || event.key === (rtl ? 'ArrowLeft' : 'ArrowRight');
      target = Math.min(Math.max(activeWord + (forward ? 1 : -1), 0), last);
    }

    if (target === activeWord) return;
    event.preventDefault();
    setActiveWord(target);
    wordRefs.current[target]?.focus();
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
        <div className="ol-pager">
          {/* `aria-live` : tourner la page doit être annoncé, sinon un lecteur
              d'écran ne signale rien et l'enfant ne sait pas où il en est. */}
          <p aria-live="polite" className="ol-page-count">
            {labels.pageCounter
              .replace('{current}', String(page))
              .replace('{total}', String(total))}
          </p>
          {total > 1 ? (
            <>
              <button
                aria-label={labels.previous}
                className="ol-pager__button"
                disabled={page <= 1}
                onClick={() => goTo(page - 1)}
                type="button"
              >
                {labels.previousGlyph}
              </button>
              <button
                aria-label={labels.next}
                className="ol-pager__button"
                disabled={isLast}
                onClick={() => goTo(page + 1)}
                type="button"
              >
                {labels.nextGlyph}
              </button>
            </>
          ) : null}
        </div>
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
            className="ol-toolbar__button"
            disabled={supported === undefined}
            onClick={speaking === 'page' ? stop : () => speak(body, 'page')}
            type="button"
          >
            {speaking === 'page' ? labels.stop : labels.listen}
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

      {/* ------------------------------------------------- panneau de texte */}
      <section
        aria-label={labels.panel}
        className="ol-reading-panel ol-reading-pane"
        data-reading-font={preferences.font}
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
            ne s'annoncerait pas comme actionnable.

            Mais UN SEUL est atteignable par Tab : le groupe porte l'aide de
            navigation, et les flèches font le reste. */}
        <p
          aria-describedby="ol-words-help"
          className="ol-prose ol-words"
          onKeyDown={moveWord}
          role="group"
        >
          {words.map((word, index) => {
            if (word.trim() === '') return <span key={`e-${index}`}>{word}</span>;
            const position = positionOf.get(index) ?? 0;
            return (
              <button
                className="ol-word"
                data-spoken={index === spokenWord ? 'true' : 'false'}
                key={`w-${index}`}
                onClick={() => speakWord(index, word)}
                onFocus={() => setActiveWord(position)}
                ref={(element) => {
                  wordRefs.current[position] = element;
                }}
                tabIndex={position === activeWord ? 0 : -1}
                type="button"
              >
                {word}
              </button>
            );
          })}
        </p>
        <p className="ol-visually-hidden" id="ol-words-help">
          {labels.wordsHelp}
        </p>
      </section>

      {/* ------------------------------------------------- aide de l'avatar
          Même carte que sur l'accueil : l'avatar et sa bulle sur fond crème.
          Deux présentations différentes pour la même chose — l'avatar qui
          parle — donneraient deux personnages. */}
      <section className="ol-panel ol-panel--row">
        {avatar}
        <p className="ol-bubble">{hint}</p>
      </section>

      {isLast ? <p className="ol-card-meta">{labels.finished}</p> : null}

      {/* ------------------------------------------------- l'action principale
          Le bouton corail de la maquette, et le SEUL bouton du bas. Tourner la
          page se fait dans l'en-tête : une rangée de boutons de plus repousse
          l'action hors de l'écran, et c'est elle qu'on vient chercher.

          Présent dès la première page quand la ressource a des questions :
          l'élève qui connaît déjà le texte ne doit pas avoir à le feuilleter
          pour y arriver. Sans questions — une leçon — l'action est la sortie,
          sur la dernière page seulement. */}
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
