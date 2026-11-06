import { NextResponse, type NextRequest } from 'next/server';
import { cookieOptions, PARENT_UNLOCK_COOKIE } from '@/lib/signed-cookie';

/**
 * ENTRÉE EN MODE ENFANT : referme le verrou parental, puis affiche l'écran de
 * l'enfant.
 *
 * Pourquoi un gestionnaire de route et pas simplement la page. Une page rendue
 * côté serveur ne peut pas écrire de cookie : Next l'interdit pendant le rendu,
 * et c'est justifié (le rendu peut être rejoué ou mis en cache). Or le verrou
 * DOIT retomber à chaque entrée en mode enfant, y compris quand quelqu'un tape
 * `/enfant` directement dans la barre d'adresse sans passer par « qui joue ? ».
 * La page constate donc, et renvoie ici ; ici on écrit, puis on y retourne.
 *
 * Le défaut corrigé : après une connexion, l'espace parent reste ouvert trente
 * minutes. Un enfant qui entrait en mode enfant pendant cette fenêtre pouvait
 * revenir à `/qui-joue`, cliquer « espace parent » et entrer sans code.
 */
export function GET(request: NextRequest): NextResponse {
  const host = request.headers.get('x-forwarded-host') ?? request.headers.get('host');
  const proto = request.headers.get('x-forwarded-proto') ?? 'http';
  const origin = host ? `${proto}://${host}` : new URL(request.url).origin;

  const response = NextResponse.redirect(new URL('/enfant', origin));

  // Suppression explicite SUR LA RÉPONSE : un `cookies().delete()` ne part pas
  // avec une redirection construite à la main (même piège que le retour des
  // liens de courriel).
  response.cookies.set(PARENT_UNLOCK_COOKIE, '', { ...cookieOptions(0), maxAge: 0 });

  return response;
}
