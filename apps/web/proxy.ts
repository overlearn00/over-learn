import { NextResponse, type NextRequest } from 'next/server';
import { CHILD_LOCK_COOKIE, PARENT_UNLOCK_COOKIE } from '@/lib/cookie-names';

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
 * `requireStaff()`, `requireUnlockedParent()`, `requireChildSwitchAllowed()`
 * et `mustEnterChildMode()` revérifient les cookies avec leur signature, et la
 * RLS de Postgres refuse les données quoi qu'en pense le navigateur. Si ce
 * fichier disparaissait, rien ne fuiterait — on verrait seulement des pages se
 * recharger pour finir sur le bon écran.
 */

/** Cookie de session écrit par @supabase/ssr : `sb-<ref>-auth-token`, parfois découpé. */
function hasSessionCookie(request: NextRequest): boolean {
  return request.cookies
    .getAll()
    .some((cookie) => cookie.name.startsWith('sb-') && cookie.name.includes('auth-token'));
}

/**
 * QUATRE RÈGLES, PARCE QUE QUATRE PORTES.
 *
 * 1. L'ESPACE PARENT demande le verrou parental (`ol_parent_unlocked`), qui
 *    dure trente minutes : un téléphone posé sur la table redevient fermé.
 *
 * 2. L'ADMINISTRATION se ferme dès que le marqueur « mode enfant engagé »
 *    (`ol_child_lock`) est posé, et se rouvre au code parental. Pas sur la
 *    fenêtre de trente minutes : elle est déjà derrière un second facteur, et
 *    la menace est le mode enfant, pas le temps qui passe. La première version
 *    de la PR 18 renvoyait un éditeur au code toutes les demi-heures et lui
 *    faisait perdre un formulaire envoyé après l'expiration (audit, point 4).
 *
 *    Le défaut d'origine (revue de la phase D, point 14) : après « Sortir du
 *    mode enfant », taper `/admin` ouvrait l'administration sans code — la
 *    session d'équipe était toujours en aal2, et plus rien ne demandait le
 *    code.
 *
 * 3. LES ÉCRANS DE L'ENFANT passent par `/enfant/entrer` quand le marqueur
 *    manque, pour qu'il soit posé : une page ne peut pas écrire de cookie.
 *    Sans cela, un parent qui laisse expirer ses trente minutes puis rend le
 *    téléphone laisserait l'enfant sur `/enfant` sans marqueur, et
 *    l'administration ouverte derrière lui.
 *
 * 4. « QUI JOUE ? » demande le code tant qu'un enfant a la main : changer
 *    d'enfant est un geste d'adulte (ADR 0076). Le marqueur seul en décide,
 *    donc l'arrivée normale, sans mode enfant engagé, reste sans code. Seule
 *    la LECTURE de la page est renvoyée ici ; l'envoi du choix est refusé par
 *    `selectChildAction` elle-même, parce qu'une redirection posée devant une
 *    action serveur renverrait son formulaire vers une autre page.
 */
function startsWith(pathname: string, path: string): boolean {
  return pathname === path || pathname.startsWith(`${path}/`);
}

/**
 * Les deux écrans du parcours de déverrouillage lui-même.
 *
 * Les fermer derrière le verrou rendrait le verrou impossible à ouvrir : on
 * renverrait vers la porte la demande d'ouverture de la porte.
 */
const LOCK_FLOW = ['/espace-parent/verrou', '/espace-parent/code/oublie'];

function redirectTo(request: NextRequest, pathname: string, target: string): NextResponse {
  const url = request.nextUrl.clone();
  url.pathname = pathname;
  url.search = '';
  url.searchParams.set('next', target);
  return NextResponse.redirect(url);
}

export function proxy(request: NextRequest): NextResponse {
  const { pathname, search } = request.nextUrl;
  const target = `${pathname}${search}`;

  if (!hasSessionCookie(request)) return redirectTo(request, '/connexion', target);

  if (LOCK_FLOW.some((path) => startsWith(pathname, path))) return NextResponse.next();

  if (startsWith(pathname, '/admin') && request.cookies.has(CHILD_LOCK_COOKIE)) {
    return redirectTo(request, '/espace-parent/verrou', target);
  }

  if (
    startsWith(pathname, '/qui-joue') &&
    request.method === 'GET' &&
    request.cookies.has(CHILD_LOCK_COOKIE) &&
    !request.cookies.has(PARENT_UNLOCK_COOKIE)
  ) {
    return redirectTo(request, '/espace-parent/verrou', target);
  }

  if (startsWith(pathname, '/espace-parent') && !request.cookies.has(PARENT_UNLOCK_COOKIE)) {
    return redirectTo(request, '/espace-parent/verrou', target);
  }

  if (
    startsWith(pathname, '/enfant') &&
    !startsWith(pathname, '/enfant/entrer') &&
    !request.cookies.has(CHILD_LOCK_COOKIE)
  ) {
    return redirectTo(request, '/enfant/entrer', target);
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
