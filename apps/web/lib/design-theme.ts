import { cookies } from 'next/headers';
import {
  defaultDesignTheme,
  designThemes,
  themeAttribute,
  type DesignThemeKey,
} from '@over-learn/design-tokens';
import { devThemesEnabled } from '@/lib/env';

/**
 * CHOIX DU THÈME DE LA DESIGN V0.
 *
 * Trois palettes coexistent le temps du choix d'Ibrahima. Le thème vit dans un
 * cookie non signé, lu par la mise en page racine, qui le repose en attribut
 * sur <html> ; le CSS généré fait le reste.
 *
 * Deux décisions à retenir :
 *
 *  - pas de signature de cookie. Signer sert à empêcher un enfant de forcer un
 *    état (le verrou parental), pas à protéger une couleur. Changer de thème ne
 *    donne accès à rien.
 *
 *  - fermé par défaut, comme la page de preuve. Hors du drapeau
 *    OVERLEARN_DEV_THEMES, le cookie est ignoré et l'application rend le thème
 *    par défaut. Le jour du choix, ce module et le drapeau disparaissent : il
 *    ne restera qu'un thème dans tokens.json.
 */

export const DESIGN_THEME_COOKIE = 'ol_design_theme';

export const designThemeAttribute = themeAttribute;

const KEYS: readonly string[] = designThemes.map((theme) => theme.key);

export function isDesignThemeKey(value: string | undefined): value is DesignThemeKey {
  return value !== undefined && KEYS.includes(value);
}

/**
 * Thème à poser sur <html>, ou `undefined` quand il n'y a rien à poser :
 * drapeau fermé, ou aucun choix exprimé. L'attribut absent est l'état normal
 * de la production — l'application rend alors `meta.defaultTheme`.
 */
export async function activeDesignTheme(): Promise<DesignThemeKey | undefined> {
  if (!devThemesEnabled()) return undefined;
  const store = await cookies();
  const value = store.get(DESIGN_THEME_COOKIE)?.value;
  return isDesignThemeKey(value) ? value : undefined;
}

/** Thème effectivement rendu, pour l'afficher sur la page de choix. */
export async function resolvedDesignTheme(): Promise<DesignThemeKey> {
  return (await activeDesignTheme()) ?? defaultDesignTheme;
}
