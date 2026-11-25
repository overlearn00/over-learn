import { cookies } from 'next/headers';
import { THEME_COOKIE } from '@/lib/cookie-names';
import { cookieOptions } from '@/lib/signed-cookie';
import { resolveTheme, type Theme } from '@/lib/theme';

/** Un an : un choix de couleurs se garde, il ne se redemande pas à chaque session. */
const THEME_COOKIE_SECONDS = 365 * 24 * 60 * 60;

/**
 * LE THÈME POSÉ SUR CE NAVIGATEUR, lu côté serveur.
 *
 * Module séparé de `lib/theme.ts` pour la même raison que `cookie-names.ts`
 * existe à côté de `signed-cookie.ts` : `lib/theme.ts` ne dépend de RIEN, donc
 * il s'importe depuis un composant client (la liste des trois valeurs y est).
 * `next/headers`, lui, n'existe que côté serveur — l'importer dans le même
 * fichier entraînerait tout le module dans un contexte qui ne peut pas le
 * charger.
 */
export async function readThemeCookie(): Promise<Theme> {
  const store = await cookies();
  return resolveTheme(store.get(THEME_COOKIE)?.value);
}

/** Pose le thème sur ce navigateur. Un an, comme la langue : c'est un réglage, pas une session. */
export async function writeThemeCookie(theme: Theme): Promise<void> {
  const store = await cookies();
  store.set(THEME_COOKIE, theme, { ...cookieOptions(THEME_COOKIE_SECONDS), httpOnly: false });
}
