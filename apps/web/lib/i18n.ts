import { cookies } from 'next/headers';
import type { SupabaseClient } from '@over-learn/db';
import {
  createServerTranslator,
  DEFAULT_LOCALE,
  getDirection,
  resolveLocale,
  type Locale,
  type Translator,
} from '@over-learn/i18n';
import { LOCALE_COOKIE } from '@/lib/signed-cookie';

/**
 * Langue d'affichage. Trois sources, dans cet ordre :
 *   1. le cookie, posé par le sélecteur de langue (visiteur non connecté inclus) ;
 *   2. la langue enregistrée sur le compte parent ;
 *   3. le français.
 *
 * Le cookie passe devant le compte parce qu'il correspond au dernier geste de
 * la personne. Les réglages écrivent les deux, donc ils ne divergent pas.
 *
 * Ce cookie n'est pas signé : il ne décide d'aucun accès, et une valeur
 * inconnue retombe sur le français.
 */
export async function getLocale(parentLocale?: string | null): Promise<Locale> {
  const store = await cookies();
  const fromCookie = store.get(LOCALE_COOKIE)?.value;
  if (fromCookie) return resolveLocale(fromCookie);
  if (parentLocale) return resolveLocale(parentLocale);
  return DEFAULT_LOCALE;
}

export interface Page {
  locale: Locale;
  direction: 'ltr' | 'rtl';
  t: Translator;
}

/** Textes + sens d'écriture pour une page. Une seule requête sur `ui_strings`. */
export async function getPage(client: SupabaseClient, parentLocale?: string | null): Promise<Page> {
  const locale = await getLocale(parentLocale);
  const t = await createServerTranslator(client, locale);
  return { locale, direction: getDirection(locale), t };
}

/** Langues réellement proposées : le sélecteur ne doit afficher qu'elles. */
export async function getActiveLanguages(
  client: SupabaseClient,
  locale: Locale,
): Promise<{ code: string; label: string }[]> {
  const { data } = await client
    .from('languages')
    .select('code, label')
    .eq('is_active', true)
    .order('sort_order');

  return (data ?? []).map((row) => {
    // Champ traduisible : la langue demandée, repli sur le français, jamais le
    // code brut à l'écran si une étiquette existe.
    const label = row.label as Record<string, string> | null;
    return { code: row.code, label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code };
  });
}
