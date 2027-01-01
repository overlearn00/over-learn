/**
 * LES NOMS DES COOKIES APPLICATIFS, SANS RIEN D'AUTRE.
 *
 * Pourquoi ce fichier existe séparément de `lib/signed-cookie.ts` : le proxy
 * (ex-middleware) a besoin de connaître le nom du cookie de verrou pour
 * décider d'une redirection, mais il ne doit RIEN importer d'autre.
 * `signed-cookie.ts` charge `node:crypto` et les variables d'environnement du
 * serveur ; importé depuis le proxy, il entraînerait tout cela dans un
 * contexte d'exécution qui n'en a pas besoin — et parfois ne le supporte pas.
 *
 * Ce module n'a donc aucune dépendance, et ne contient aucun secret : un nom de
 * cookie se lit dans n'importe quel navigateur.
 */

/** Le code parental vient d'être validé sur ce navigateur. */
export const PARENT_UNLOCK_COOKIE = 'ol_parent_unlocked';

/** L'identifiant du profil enfant qui joue. Jamais son prénom. */
export const ACTIVE_CHILD_COOKIE = 'ol_child';

/**
 * Le mode enfant a été engagé sur ce navigateur, et aucun code parental n'a
 * été saisi depuis. C'est ce marqueur — et non la fenêtre de trente minutes du
 * verrou parental — qui garde l'administration.
 */
export const CHILD_LOCK_COOKIE = 'ol_child_lock';

/**
 * Un lien reçu par courriel vient de prouver l'accès à la boîte du compte :
 * pendant quelques minutes, un mot de passe peut être choisi sans l'ancien.
 */
export const PASSWORD_LINK_COOKIE = 'ol_password_link';

/**
 * Un lien reçu par courriel vient d'être vérifié, et l'écran `/auth/confirmer`
 * demande s'il faut ouvrir ce compte ici. Signé, quelques minutes, et envoyé
 * aux seules adresses sous `/auth`.
 */
export const PENDING_LINK_COOKIE = 'ol_pending_link';

/** La langue choisie. Ne décide d'aucun accès, donc non signé. */
export const LOCALE_COOKIE = 'ol_locale';

/**
 * LE THÈME CHOISI : « auto », « light » ou « dark ».
 *
 * Pourquoi un cookie et non le stockage local du navigateur : c'est le SERVEUR
 * qui pose `data-theme` sur `<html>`. Une valeur lue en JavaScript après le
 * premier rendu arriverait trop tard — la page s'afficherait une fraction de
 * seconde dans le mauvais mode, ce qui est précisément ce qu'on veut éviter.
 *
 * Ne décide d'aucun accès, donc non signé, et lisible par le navigateur.
 */
export const THEME_COOKIE = 'ol_theme';
