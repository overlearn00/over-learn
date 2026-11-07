import { NextResponse, type NextRequest } from 'next/server';

/**
 * PROTECTION DES ROUTES, côté serveur, avant le rendu.
 *
 * Next 16 a renommé le « middleware » en « proxy » : même fichier unique à la
 * racine, même exécution avant les routes.
 *
 * Ce qu'il fait : renvoyer vers la connexion quand aucun cookie de session
 * Supabase n'est présent. C'est un contrôle OPTIMISTE, et c'est volontaire :
 *  - on ne lit pas la base ici (le proxy tourne parfois sur un CDN, et une
 *    requête réseau à chaque page coûterait cher pour rien) ;
 *  - un cookie présent ne prouve rien : il peut être expiré ou trafiqué.
 *
 * La vraie barrière est ailleurs, en deux couches : `requireParent()` valide le
 * jeton auprès du serveur d'authentification à chaque page, et la RLS de
 * Postgres refuse les données quoi qu'en pense le navigateur. Si ce fichier
 * disparaissait, rien ne fuiterait — on verrait seulement des pages se
 * recharger pour finir sur l'écran de connexion.
 */

/** Cookie de session écrit par @supabase/ssr : `sb-<ref>-auth-token`, parfois découpé. */
function hasSessionCookie(request: NextRequest): boolean {
  return request.cookies
    .getAll()
    .some((cookie) => cookie.name.startsWith('sb-') && cookie.name.includes('auth-token'));
}

export function proxy(request: NextRequest): NextResponse {
  if (hasSessionCookie(request)) return NextResponse.next();

  const url = request.nextUrl.clone();
  const target = `${url.pathname}${url.search}`;
  url.pathname = '/connexion';
  url.search = '';
  url.searchParams.set('next', target);

  return NextResponse.redirect(url);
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
