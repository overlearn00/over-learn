'use client';

import { useRef } from 'react';
import { setThemeAction } from '@/app/actions';
import { Icon } from '@/components/icon';
import { THEMES, type Theme } from '@/lib/theme';

/**
 * CHOIX DU THÈME, COMPACT — la version de la barre du haut.
 *
 * Même dessin et même raisonnement que `LanguageSelect`, pour une raison
 * simple : ce sont deux réglages d'affichage posés au même endroit, et deux
 * commandes qui se ressemblent s'apprennent une fois.
 *
 * C'est un FORMULAIRE, et c'est volontaire : changer de thème écrit un cookie.
 * `requestSubmit()` n'est qu'un raccourci posé sur un formulaire qui marche
 * déjà sans JavaScript — sans script, le bouton du `<noscript>` l'envoie.
 *
 * L'étiquette est cachée à l'oeil, pas supprimée : un `<select>` sans nom
 * accessible s'annonce « liste » et rien d'autre.
 */
export function ThemeSelect({
  theme,
  label,
  labels,
  submitLabel,
  /**
   * Présentation en CHAMP, avec son étiquette visible : c'est la forme des
   * réglages de l'élève, où la commande n'est pas une icône dans une barre
   * mais une ligne d'un écran qu'on lit. Le comportement est le même.
   */
  field = false,
}: {
  theme: Theme;
  label: string;
  labels: Record<Theme, string>;
  submitLabel: string;
  field?: boolean;
}) {
  const form = useRef<HTMLFormElement>(null);

  return (
    <form action={setThemeAction} className={field ? 'ol-field' : 'ol-language'} ref={form}>
      <label className={field ? undefined : 'ol-visually-hidden'} htmlFor="theme">
        {label}
      </label>
      {field ? null : <Icon name="theme" />}
      <select
        className={field ? 'ol-input' : 'ol-input ol-language__select'}
        defaultValue={theme}
        id="theme"
        name="theme"
        onChange={() => form.current?.requestSubmit()}
        title={label}
      >
        {THEMES.map((value) => (
          <option key={value} value={value}>
            {labels[value]}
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
