/**
 * Langues et sens d'écriture.
 *
 * L'arabe n'est pas livré en phase 0, mais il figure ici dès maintenant :
 * c'est ce qui force le code à passer par `getDirection()` au lieu de supposer
 * « de gauche à droite », et donc à rester compatible RTL.
 */
export const LOCALES = ['fr', 'en'] as const;
export type Locale = (typeof LOCALES)[number];

export const DEFAULT_LOCALE: Locale = 'fr';

/** Sens d'écriture par langue. `ar` est volontairement listé avant d'être proposé. */
const DIRECTIONS: Record<string, 'ltr' | 'rtl'> = {
  fr: 'ltr',
  en: 'ltr',
  ar: 'rtl',
};

export function getDirection(locale: string): 'ltr' | 'rtl' {
  return DIRECTIONS[locale] ?? 'ltr';
}

export function isLocale(value: unknown): value is Locale {
  return typeof value === 'string' && (LOCALES as readonly string[]).includes(value);
}

/** Lit une langue non fiable (query string, en-tête, profil) et retombe sur le français. */
export function resolveLocale(value: unknown): Locale {
  return isLocale(value) ? value : DEFAULT_LOCALE;
}
