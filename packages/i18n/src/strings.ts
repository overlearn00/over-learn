/**
 * Traduction de l'interface.
 *
 * Trois niveaux, dans cet ordre : langue demandée -> français de la base ->
 * fichier de repli français embarqué (généré depuis la base par `pnpm i18n:pull`).
 * Le dernier niveau existe pour le premier chargement, le hors-ligne ET LA PANNE
 * DE BASE : sans lui, une app lancée avant la réponse du réseau afficherait des
 * clés brutes, et le web répondait 500 (voir l'en-tête de `load.ts`).
 *
 * Chaque niveau porte SA LANGUE avec lui. Un texte venu du repli français est
 * français : c'est la règle de pluriel française et la typographie française
 * qu'il faut lui appliquer, même si la page est demandée en anglais. Sinon
 * « {count, plural, one {# badge} other {# badges}} » tiré du repli serait
 * résolu avec les règles de l'anglais, qui ne traite pas 0 comme un singulier.
 */
import fallbackFr from '../fallback.fr.json';
import { DEFAULT_LOCALE, type Locale } from './locale';
import { formatMessage } from './message';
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

export function createTranslator(options: TranslatorOptions): Translator {
  const { strings, locale, frenchStrings, onMissing } = options;
  const missing = new Set<string>();

  /**
   * Descend la cascade et rend AUSSI la langue du texte trouvé. Les deux
   * derniers niveaux sont français par construction : `frenchStrings` vient de
   * la base, `bundledFallback` est `fallback.fr.json`.
   */
  const resolve = (key: string): { value: string; lang: Locale } | undefined => {
    const own = strings[key];
    if (own !== undefined) return { value: own, lang: locale };
    const fromBase = frenchStrings?.[key];
    if (fromBase !== undefined) return { value: fromBase, lang: DEFAULT_LOCALE };
    const bundled = bundledFallback[key];
    if (bundled !== undefined) return { value: bundled, lang: DEFAULT_LOCALE };
    return undefined;
  };

  const translate = (key: string, vars?: Readonly<Record<string, string | number>>): string => {
    const found = resolve(key);

    if (found === undefined) {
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
    // Variables ET pluriels : « {count, plural, one {# badge} other {# badges}} »
    // est résolu ici avec la règle de la langue DU TEXTE (`Intl.PluralRules`),
    // pas de celle de la page — voir l'en-tête. Jamais de concaténation de
    // phrases : l'ordre des mots change selon la langue.
    return applyTypography(formatMessage(found.value, vars, found.lang), found.lang);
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
