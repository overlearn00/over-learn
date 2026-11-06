/**
 * Chargement des textes depuis Postgres. Une seule requête : on prend le
 * français ET la langue demandée, parce qu'un repli qui exige un second
 * aller-retour réseau ne sert à rien hors-ligne.
 */
import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from './locale';
import { createTranslator, mergeStrings, type Translator, type UiStrings } from './strings';

export interface LoadedUiStrings {
  requested: UiStrings;
  french: UiStrings;
}

export async function loadUiStrings(
  client: SupabaseClient,
  locale: Locale,
): Promise<LoadedUiStrings> {
  const langs = locale === DEFAULT_LOCALE ? [DEFAULT_LOCALE] : [locale, DEFAULT_LOCALE];
  const { data, error } = await client
    .from('ui_strings')
    .select('key, lang, value')
    .in('lang', langs);

  if (error) throw new Error(`Lecture de ui_strings impossible : ${error.message}`);

  const french: Record<string, string> = {};
  const requested: Record<string, string> = {};
  for (const row of data ?? []) {
    if (row.lang === DEFAULT_LOCALE) french[row.key] = row.value;
    if (row.lang === locale) requested[row.key] = row.value;
  }
  return { requested, french };
}

export async function createServerTranslator(
  client: SupabaseClient,
  locale: Locale,
): Promise<Translator> {
  const { requested, french } = await loadUiStrings(client, locale);
  return createTranslator({
    strings: mergeStrings(french, requested),
    frenchStrings: french,
    locale,
  });
}
