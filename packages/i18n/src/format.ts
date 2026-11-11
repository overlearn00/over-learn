/**
 * Formatage par locale. Aucune date, aucun nombre, aucun prix ne doit être
 * assemblé à la main : « 15 €/mois » s'écrit différemment en anglais, et un
 * format écrit en dur casse dès la première langue ajoutée.
 */
import type { Locale } from './locale';

export function formatDate(
  value: Date | string,
  locale: Locale,
  options: Intl.DateTimeFormatOptions = { dateStyle: 'long' },
): string {
  const date = typeof value === 'string' ? new Date(value) : value;
  return new Intl.DateTimeFormat(locale, options).format(date);
}

export function formatDateTime(value: Date | string, locale: Locale): string {
  return formatDate(value, locale, { dateStyle: 'long', timeStyle: 'short' });
}

export function formatNumber(
  value: number,
  locale: Locale,
  options: Intl.NumberFormatOptions = {},
): string {
  return new Intl.NumberFormat(locale, options).format(value);
}

/** Les montants circulent en centimes : un prix ne doit jamais être un flottant. */
export function formatPriceFromCents(
  cents: number,
  locale: Locale,
  currency = 'EUR',
  options: { hideWholeCents?: boolean } = {},
): string {
  // `hideWholeCents` : un tarif rond s'écrit « 15 € » et non « 15,00 € ».
  // Deux décimales inutiles sur un tarif horaire donnent un air de facture, et
  // la maquette les écrit sans. La règle ne s'applique QUE si le montant tombe
  // juste : 15,50 € garde ses centimes, sinon on mentirait sur le prix.
  const whole = options.hideWholeCents === true && cents % 100 === 0;
  return new Intl.NumberFormat(locale, {
    style: 'currency',
    currency,
    ...(whole ? { minimumFractionDigits: 0, maximumFractionDigits: 0 } : {}),
  }).format(cents / 100);
}

export function formatRelativeDays(days: number, locale: Locale): string {
  return new Intl.RelativeTimeFormat(locale, { numeric: 'auto' }).format(days, 'day');
}

/**
 * Une liste d'éléments, dans la langue de la page.
 *
 * Pourquoi cette fonction existe : la recette du 11 novembre 2026 a trouvé, à
 * l'écran de simulation, la phrase « elles doivent finir par
 * @test.overlearn.fr,.test ». La valeur brute d'un réglage était recopiée
 * telle quelle ; la virgule séparait deux suffixes mais se lisait comme un seul
 * domaine mal écrit. Aucune langue ne sépare une liste par une virgule collée,
 * et le dernier séparateur n'est pas le même que les précédents : « a, b et c »
 * en français, « a, b, and c » en anglais.
 *
 * `disjunction` (« ou ») et non `conjunction` (« et ») : une liste de suffixes
 * autorisés offre des CHOIX. « Finir par A et B » demanderait les deux.
 */
export function formatList(
  values: readonly string[],
  locale: Locale,
  type: 'conjunction' | 'disjunction' = 'disjunction',
): string {
  return new Intl.ListFormat(locale, { style: 'long', type }).format(values);
}
