/**
 * Traduction de l'interface.
 *
 * Trois niveaux, dans cet ordre : langue demandée -> français de la base ->
 * fichier de repli français embarqué (généré depuis la base par `pnpm i18n:pull`).
 * Le dernier niveau existe pour le premier chargement et le hors-ligne : sans lui,
 * une app lancée avant la réponse du réseau afficherait des clés brutes.
 */
import fallbackFr from '../fallback.fr.json';
import { DEFAULT_LOCALE, type Locale } from './locale';
import { applyTypography } from './typography';

export type UiStrings = Readonly<Record<string, string>>;

export const bundledFallback: UiStrings = fallbackFr as UiStrings;

export type MissingStringHandler = (key: string, locale: Locale) => void;

export interface TranslatorOptions {
  /** Textes de la langue demandée, tels que lus dans `ui_strings`. */
  strings: UiStrings;
  locale: Locale;
  /** Textes français issus de la base, utilisés avant le repli embarqué. */
  frenchStrings?: UiStrings;
  onMissing?: MissingStringHandler;
}

export interface Translator {
  (key: string, vars?: Readonly<Record<string, string | number>>): string;
  locale: Locale;
  /** Clés demandées et introuvables : remontées par la page de preuve et les tests. */
  readonly missing: ReadonlySet<string>;
}

/** Remplace {prenom} par sa valeur. Jamais de concaténation de phrases : l'ordre des mots change selon la langue. */
function interpolate(template: string, vars?: Readonly<Record<string, string | number>>): string {
  if (!vars) return template;
  return template.replace(/\{(\w+)\}/g, (match, name: string) =>
    name in vars ? String(vars[name]) : match,
  );
}

export function createTranslator(options: TranslatorOptions): Translator {
  const { strings, locale, frenchStrings, onMissing } = options;
  const missing = new Set<string>();

  const translate = (key: string, vars?: Readonly<Record<string, string | number>>): string => {
    const value =
      strings[key] ??
      (locale === DEFAULT_LOCALE ? undefined : frenchStrings?.[key]) ??
      frenchStrings?.[key] ??
      bundledFallback[key];

    if (value === undefined) {
      missing.add(key);
      onMissing?.(key, locale);
      // Jamais la clé brute à l'écran : une chaîne vide est moins pire qu'un
      // « home.cta.start » affiché à un élève. Le trou se voit dans `missing`.
      return '';
    }
    /*
      LA TYPOGRAPHIE EST POSÉE ICI, au dernier moment, et pour tout le monde.
      Après l'interpolation : « Série : {days} jours » et le prénom inséré
      passent par la même règle. Le texte stocké dans `ui_strings` garde ses
      espaces ordinaires — c'est ce qu'Aïda tape, et c'est ce qu'elle relit.
    */
    return applyTypography(interpolate(value, vars), locale);
  };

  const t = translate as Translator;
  t.locale = locale;
  Object.defineProperty(t, 'missing', { get: () => missing });
  return t;
}

/** Fusionne les lignes de `ui_strings` : le français d'abord, la langue demandée par-dessus. */
export function mergeStrings(french: UiStrings, requested: UiStrings): UiStrings {
  return { ...french, ...requested };
}
