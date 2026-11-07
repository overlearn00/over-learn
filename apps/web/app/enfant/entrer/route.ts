import { NextResponse } from 'next/server';
import { appUrl } from '@/lib/env';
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
 *
 * La destination vient d'`appUrl()`, jamais des en-têtes de la requête.
 * `x-forwarded-host` et `x-forwarded-proto` sont écrits par le client : une
 * requête forgée les remplaçait par un autre domaine, et la réponse renvoyait
 * l'enfant chez l'attaquant — avec, au passage, l'adresse d'origine en
 * `Referer`. L'application connaît sa propre adresse ; elle n'a pas à la
 * demander à qui l'appelle.
 */
export function GET(): NextResponse {
  const response = NextResponse.redirect(new URL('/enfant', appUrl()));

  // Suppression explicite SUR LA RÉPONSE : un `cookies().delete()` ne part pas
  // avec une redirection construite à la main (même piège que le retour des
  // liens de courriel).
  response.cookies.set(PARENT_UNLOCK_COOKIE, '', { ...cookieOptions(0), maxAge: 0 });

  return response;
}
