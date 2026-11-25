/**
 * LE CHOIX DU THÈME : automatique, clair, sombre.
 *
 * Jusqu'ici l'application suivait `prefers-color-scheme` et rien d'autre. Un
 * téléphone réglé en sombre affichait donc l'application en sombre, sans
 * recours — et un parent qui préfère le clair pour lire avec son enfant, ou un
 * enfant qui préfère le sombre sur une tablette familiale réglée en clair,
 * n'avait aucun moyen de le dire.
 *
 * TROIS VALEURS ET PAS DEUX. « Automatique » n'est pas « clair » : c'est
 * l'absence de choix, donc le suivi du système. Un interrupteur à deux
 * positions obligerait à figer un mode le jour où l'on y touche une fois.
 *
 * LE MÉCANISME EST CELUI DE LA CHARTE. `tokens.css` déclare le mode sombre
 * deux fois :
 *
 *   @media (prefers-color-scheme: dark) { :root:not([data-theme='light']) { … } }
 *   :root[data-theme='dark'] { … }
 *
 * Donc : pas d'attribut = automatique ; `data-theme="light"` neutralise la
 * media query ; `data-theme="dark"` force le sombre. Rien à ajouter au CSS
 * généré, et aucun script côté navigateur.
 */

export const THEMES = ['auto', 'light', 'dark'] as const;

export type Theme = (typeof THEMES)[number];

/** « Automatique » est le défaut : le produit suit le système tant qu'on ne lui dit rien. */
export const DEFAULT_THEME: Theme = 'auto';

export function isTheme(value: unknown): value is Theme {
  return typeof value === 'string' && (THEMES as readonly string[]).includes(value);
}

/** Une valeur absente, inconnue ou d'un ancien format retombe sur « automatique ». */
export function resolveTheme(value: unknown): Theme {
  return isTheme(value) ? value : DEFAULT_THEME;
}

/**
 * L'attribut `data-theme` à poser sur `<html>`, ou `undefined` en automatique.
 *
 * `undefined` et non la chaîne « auto » : l'attribut lui-même est le signal.
 * Un `data-theme="auto"` ferait échouer `:root:not([data-theme='light'])` ?
 * non — mais il n'aurait aucun sens dans le CSS, et un sélecteur écrit un jour
 * sur `[data-theme]` croirait qu'un choix a été fait.
 */
export function themeAttribute(theme: Theme): 'light' | 'dark' | undefined {
  return theme === 'auto' ? undefined : theme;
}
