import { NextResponse, type NextRequest } from 'next/server';
import { PARENT_UNLOCK_COOKIE } from '@/lib/cookie-names';

/**
 * PROTECTION DES ROUTES, côté serveur, avant le rendu.
 *
 * Next 16 a renommé le « middleware » en « proxy » : même fichier unique à la
 * racine, même exécution avant les routes.
 *
 * Ce qu'il fait : renvoyer vers la connexion quand aucun cookie de session
 * Supabase n'est présent, et vers le code parental quand une porte d'adulte
 * est demandée sans que le verrou soit ouvert. C'est un contrôle OPTIMISTE, et
 * c'est volontaire :
 *  - on ne lit pas la base ici (le proxy tourne parfois sur un CDN, et une
 *    requête réseau à chaque page coûterait cher pour rien) ;
 *  - on ne vérifie pas la SIGNATURE des cookies : on regarde s'ils sont là.
 *    Un cookie présent ne prouve rien, il peut être expiré ou trafiqué.
 *
 * La vraie barrière est ailleurs, en trois couches : `requireParent()` valide
 * le jeton auprès du serveur d'authentification à chaque page,
 * `requireStaff()` et `requireUnlockedParent()` revérifient le verrou avec la
 * signature du cookie, et la RLS de Postgres refuse les données quoi qu'en
 * pense le navigateur. Si ce fichier disparaissait, rien ne fuiterait — on
 * verrait seulement des pages se recharger pour finir sur le bon écran.
 */

/** Cookie de session écrit par @supabase/ssr : `sb-<ref>-auth-token`, parfois découpé. */
function hasSessionCookie(request: NextRequest): boolean {
  return request.cookies
    .getAll()
    .some((cookie) => cookie.name.startsWith('sb-') && cookie.name.includes('auth-token'));
}

/**
 * LES PORTES D'ADULTE : l'espace parent ET l'administration.
 *
 * DÉFAUT RELEVÉ À LA REVUE DE LA PHASE D. Après « Sortir du mode enfant »,
 * l'écran du code parental s'affichait bien — mais taper `/admin` à la main
 * ouvrait l'administration sans code. La session d'équipe était toujours en
 * aal2, `is_staff()` répondait vrai, et plus rien ne demandait le code : le
 * verrou protégeait l'espace parent et oubliait l'administration, qui est
 * pourtant la porte la plus sensible du produit — c'est de là qu'on lit les
 * familles, qu'on publie du contenu et qu'on crée des comptes d'équipe.
 *
 * Le verrou est posé sur le NAVIGATEUR, et il vaut donc pour les deux. Entrer
 * en mode enfant efface ce cookie (`/enfant/entrer`), et sortir du mode enfant
 * aussi : « mode enfant engagé » et « verrou fermé » sont la même situation
 * vue de deux côtés, et toutes deux redemandent le code.
 */
const ADULT_PATHS = ['/admin', '/espace-parent'];

/**
 * Les deux écrans du parcours de déverrouillage lui-même.
 *
 * Les fermer derrière le verrou rendrait le verrou impossible à ouvrir : on
 * renverrait vers la porte la demande d'ouverture de la porte.
 */
const LOCK_FLOW = ['/espace-parent/verrou', '/espace-parent/code/oublie'];

function needsParentUnlock(pathname: string): boolean {
  if (LOCK_FLOW.some((path) => pathname === path || pathname.startsWith(`${path}/`))) return false;
  return ADULT_PATHS.some((path) => pathname === path || pathname.startsWith(`${path}/`));
}

export function proxy(request: NextRequest): NextResponse {
  const url = request.nextUrl.clone();
  const target = `${url.pathname}${url.search}`;

  if (!hasSessionCookie(request)) {
    url.pathname = '/connexion';
    url.search = '';
    url.searchParams.set('next', target);
    return NextResponse.redirect(url);
  }

  if (needsParentUnlock(url.pathname) && !request.cookies.has(PARENT_UNLOCK_COOKIE)) {
    url.pathname = '/espace-parent/verrou';
    url.search = '';
    url.searchParams.set('next', target);
    return NextResponse.redirect(url);
  }

  return NextResponse.next();
}

export const config = {
  // Seules les pages réservées. La page d'accueil, les CGU et les écrans
  // d'authentification doivent rester ouverts, y compris aux moteurs.
  matcher: [
    '/admin/:path*',
    '/espace-parent/:path*',
    '/bienvenue/:path*',
    '/apres-connexion',
    '/qui-joue',
    '/enfant/:path*',
    '/nouveau-mot-de-passe',
  ],
};
