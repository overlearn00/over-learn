import { NextResponse } from 'next/server';
import { appUrl } from '@/lib/env';
import { internalPath } from '@/lib/safe-next';
import {
  CHILD_LOCK_COOKIE,
  CHILD_LOCK_SECONDS,
  cookieOptions,
  PARENT_UNLOCK_COOKIE,
  PASSWORD_LINK_COOKIE,
  seal,
} from '@/lib/signed-cookie';
import { getActiveChildId } from '@/lib/session';
import { getServerClient } from '@/lib/supabase';

/**
 * ENTRÉE EN MODE ENFANT : referme le verrou parental, puis affiche l'écran
 * DEMANDÉ.
 *
 * Pourquoi un gestionnaire de route et pas simplement la page. Une page rendue
 * côté serveur ne peut pas écrire de cookie : Next l'interdit pendant le rendu,
 * et c'est justifié (le rendu peut être rejoué ou mis en cache). Or le verrou
 * DOIT retomber à chaque entrée en mode enfant, y compris quand quelqu'un tape
 * `/enfant` directement dans la barre d'adresse sans passer par « qui joue ? ».
 * La page constate donc, et renvoie ici ; ici on écrit, puis on y retourne.
 *
 * Le défaut corrigé en phase 2 : après une connexion, l'espace parent reste
 * ouvert trente minutes. Un enfant qui entrait en mode enfant pendant cette
 * fenêtre pouvait revenir à `/qui-joue`, cliquer « espace parent » et entrer
 * sans code.
 *
 * LE DÉFAUT CORRIGÉ EN DESIGN V1 : la destination était toujours `/enfant`.
 * Tant que le mode enfant n'avait que des cartes sur son accueil, cela ne se
 * voyait pas. Avec « Reprendre une ressource », l'accueil renvoie vers une page
 * PRÉCISE (`/enfant/lire/texte/x?page=2`) : si le verrou était encore ouvert,
 * l'enfant retombait sur l'accueil et perdait sa page. La page demandée est donc
 * transportée en `?next=`, et validée comme partout ailleurs — une destination
 * non vérifiée ferait de ce lien un outil de hameçonnage.
 *
 * La destination vient d'`appUrl()`, jamais des en-têtes de la requête.
 * `x-forwarded-host` et `x-forwarded-proto` sont écrits par le client : une
 * requête forgée les remplaçait par un autre domaine, et la réponse renvoyait
 * l'enfant chez l'attaquant — avec, au passage, l'adresse d'origine en
 * `Referer`. L'application connaît sa propre adresse ; elle n'a pas à la
 * demander à qui l'appelle.
 */
export async function GET(request: Request): Promise<NextResponse> {
  const asked = new URL(request.url).searchParams.get('next');

  // Chemin interne OBLIGATOIREMENT dans le mode enfant : un `?next=` qui
  // pointerait vers l'espace parent referait exactement le trou que ce
  // gestionnaire est là pour fermer.
  const candidate = internalPath(asked, '/enfant');
  const destination =
    candidate === '/enfant' || candidate.startsWith('/enfant/') ? candidate : '/enfant';

  const client = await getServerClient();
  const { data } = await client.auth.getUser();

  // SANS ENFANT CHOISI, PERSONNE N'ENTRE EN MODE ENFANT. Poser le marqueur
  // ici ferait demander le code à un parent qui vient de se connecter et
  // ouvre `/enfant` depuis un favori. Rien n'est touché : si le marqueur est
  // déjà posé, « Qui joue ? » demandera le code lui-même.
  if (data.user && !(await getActiveChildId(data.user.id))) {
    return NextResponse.redirect(new URL('/qui-joue', appUrl()));
  }

  const response = NextResponse.redirect(new URL(destination, appUrl()));

  // Suppression explicite SUR LA RÉPONSE : un `cookies().delete()` ne part pas
  // avec une redirection construite à la main (même piège que le retour des
  // liens de courriel).
  response.cookies.set(PARENT_UNLOCK_COOKIE, '', { ...cookieOptions(0), maxAge: 0 });
  // Et avec lui la preuve d'un lien de mot de passe resté ouvert.
  response.cookies.set(PASSWORD_LINK_COOKIE, '', { ...cookieOptions(0), maxAge: 0 });

  /*
    ET LE MARQUEUR « MODE ENFANT ENGAGÉ » EST POSÉ (audit de la PR 18, point 4).

    C'est lui qui garde l'administration. Il doit être posé ICI, et pas
    seulement quand on choisit un profil : un parent qui tape son code, laisse
    passer les trente minutes et rend le téléphone, laisse l'enfant arriver sur
    `/enfant` sans repasser par « qui joue ? ». Les écrans de l'enfant renvoient
    ici quand le marqueur manque, et c'est ici qu'il s'écrit.

    Le marqueur est lié au compte : il faut donc savoir qui est connecté. Sans
    session, le proxy aurait déjà renvoyé vers la connexion ; on ne pose rien.
  */
  if (data.user) {
    response.cookies.set(
      CHILD_LOCK_COOKIE,
      seal('engaged', data.user.id, CHILD_LOCK_SECONDS),
      cookieOptions(CHILD_LOCK_SECONDS),
    );
  }

  return response;
}
