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
export function formatPriceFromCents(cents: number, locale: Locale, currency = 'EUR'): string {
  return new Intl.NumberFormat(locale, { style: 'currency', currency }).format(cents / 100);
}

export function formatRelativeDays(days: number, locale: Locale): string {
  return new Intl.RelativeTimeFormat(locale, { numeric: 'auto' }).format(days, 'day');
}
