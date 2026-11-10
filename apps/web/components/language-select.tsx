'use client';

import { useRef } from 'react';
import { setLocaleAction } from '@/app/actions';
import { Icon } from '@/components/icon';

/**
 * CHOIX DE LA LANGUE, COMPACT.
 *
 * Avant : une étiquette « Langue », une liste, et un bouton « Enregistrer ».
 * Trois objets dans la barre du haut de chaque écran pour un réglage qu'on
 * change une fois par an, et un bouton « Enregistrer » qui entrait en
 * concurrence avec celui des formulaires de la page — les tests de bout en bout
 * devaient d'ailleurs préciser « celui qui est dans le contenu ».
 *
 * Maintenant : un globe, la liste, et rien d'autre. Le changement s'applique
 * à la sélection.
 *
 * Pourquoi c'est tout de même un FORMULAIRE, et le seul composant client de la
 * barre : changer de langue ÉCRIT (un cookie, et la préférence du compte). Un
 * lien GET qui modifie l'état se ferait précharger par le navigateur. Le
 * `requestSubmit()` n'est donc qu'un raccourci posé sur un formulaire qui
 * fonctionne déjà sans lui : sans JavaScript, le bouton du `<noscript>`
 * l'envoie à la main.
 *
 * L'étiquette n'est pas supprimée, elle est seulement cachée à l'oeil : un
 * `<select>` sans nom accessible s'annonce « liste » et rien d'autre.
 */
export function LanguageSelect({
  languages,
  locale,
  label,
  submitLabel,
}: {
  languages: { code: string; label: string }[];
  locale: string;
  label: string;
  submitLabel: string;
}) {
  const form = useRef<HTMLFormElement>(null);

  return (
    <form action={setLocaleAction} className="ol-language" ref={form}>
      <label className="ol-visually-hidden" htmlFor="locale">
        {label}
      </label>
      <Icon name="language" />
      <select
        className="ol-input ol-language__select"
        defaultValue={locale}
        id="locale"
        name="locale"
        onChange={() => form.current?.requestSubmit()}
        title={label}
      >
        {languages.map((language) => (
          <option key={language.code} value={language.code}>
            {language.label}
          </option>
        ))}
      </select>
      <noscript>
        <button className="ol-button" type="submit">
          {submitLabel}
        </button>
      </noscript>
    </form>
  );
}
