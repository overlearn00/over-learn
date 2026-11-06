/**
 * DESTINATIONS DE REDIRECTION : un seul endroit, une seule règle.
 *
 * Plusieurs écrans transportent une destination (`?next=…`) : la connexion
 * avant une action sensible, le retour des liens de courriel, la porte du code
 * parental. Si l'un d'eux accepte une URL étrangère, le site devient un outil
 * de hameçonnage : un lien `overlearn.fr/connexion?next=…` qui finit sur une
 * fausse page de connexion, avec notre nom de domaine dans l'historique.
 *
 * Le contrôle précédent — « commence par `/` et pas par `//` » — laissait
 * passer `/\evil.com`. Les navigateurs traitent la barre inversée comme une
 * barre oblique dans une URL : ils lisent `//evil.com`, c'est-à-dire un autre
 * site. La même logique écrite à trois endroits, c'était aussi trois occasions
 * de se tromper ; il n'y en a plus qu'une.
 *
 * Règle : on RÉSOUT la destination contre notre propre origine et on n'accepte
 * que ce qui y reste. Ce n'est plus une liste d'interdits — qu'on oublie
 * toujours de compléter — mais une autorisation explicite.
 *
 * `resolveInternalPath` est pure : elle se teste sans navigateur ni base.
 * `internalPath` est son usage courant, avec l'origine de l'application.
 */
import { appUrl } from '@/lib/env';

/** Caractères qui n'ont rien à faire dans un chemin et qui servent à masquer une cible. */
// eslint-disable-next-line no-control-regex
const FORBIDDEN = /[\u0000-\u001f\u007f\s\\]/;

export function resolveInternalPath(candidate: unknown, origin: string, fallback: string): string {
  if (typeof candidate !== 'string' || candidate.length === 0) return fallback;

  // Une barre inversée encodée (`%5C`) redevient une barre inversée dès qu'un
  // intermédiaire décode l'URL : on la refuse comme la vraie.
  let decoded: string;
  try {
    decoded = decodeURIComponent(candidate);
  } catch {
    // Encodage invalide : on ne cherche pas à deviner ce que l'auteur voulait.
    return fallback;
  }

  if (FORBIDDEN.test(candidate) || FORBIDDEN.test(decoded)) return fallback;

  // Un chemin, pas une adresse : `https://evil.com` et `//evil.com` sortent ici.
  if (!candidate.startsWith('/') || candidate.startsWith('//')) return fallback;

  let resolved: URL;
  let base: URL;
  try {
    base = new URL(origin);
    resolved = new URL(candidate, base);
  } catch {
    return fallback;
  }

  // Le verrou final : après résolution, on doit être resté chez nous.
  if (resolved.origin !== base.origin) return fallback;

  // Le fragment ne sert à rien côté serveur et n'est jamais envoyé : on le jette.
  return `${resolved.pathname}${resolved.search}`;
}

/** Usage courant : la destination doit rester sur l'origine de l'application. */
export function internalPath(candidate: unknown, fallback: string): string {
  return resolveInternalPath(candidate, appUrl(), fallback);
}
