import { createHmac, timingSafeEqual } from 'node:crypto';
import { cookieSecret, isProduction } from '@/lib/env';

/**
 * Cookies applicatifs SIGNÉS.
 *
 * Cinq cookies. Les quatre premiers ne contiennent aucune donnée personnelle :
 *  - `ol_parent_unlocked` : le code parental vient d'être validé ;
 *  - `ol_child_lock` : un enfant a la main sur ce navigateur ;
 *  - `ol_password_link` : un lien reçu par courriel vient d'être vérifié ;
 *  - `ol_child` : l'identifiant du profil enfant qui joue ;
 *  - `ol_pending_link` : le compte qu'un lien propose d'ouvrir, en attente d'un
 *    oui (`lib/pending-link.ts`). Il porte l'adresse à afficher et de quoi ouvrir
 *    la session, comme le cookie de session lui-même : jamais plus de dix
 *    minutes, et jamais hors de `/auth`.
 *
 * Pourquoi signer. Les trois premiers sont des décisions d'autorisation portées
 * par le navigateur : sans signature, il suffirait de les écrire à la main pour
 * entrer dans l'espace parent. `ol_child` porte un identifiant : sans signature, on pourrait écrire
 * celui d'un enfant d'une autre famille. La RLS refuserait de le lire — c'est
 * elle la vraie barrière — mais mieux vaut que la valeur soit déjà invalide.
 *
 * Contenu signé : valeur + identifiant du compte + date d'expiration. Lier le
 * compte empêche de réutiliser un cookie d'une session dans une autre.
 */
const SEPARATOR = '.';

function sign(payload: string): string {
  return createHmac('sha256', cookieSecret()).update(payload).digest('base64url');
}

export function seal(value: string, userId: string, lifetimeSeconds: number): string {
  const expiresAt = Math.floor(Date.now() / 1000) + lifetimeSeconds;
  const payload = [value, userId, String(expiresAt)].join(SEPARATOR);
  return [payload, sign(payload)].join(SEPARATOR);
}

export function unseal(sealed: string | undefined, userId: string): string | null {
  if (!sealed) return null;

  const parts = sealed.split(SEPARATOR);
  if (parts.length !== 4) return null;

  const [value, cookieUserId, expiresAt, signature] = parts as [string, string, string, string];
  const payload = [value, cookieUserId, expiresAt].join(SEPARATOR);

  const expected = Buffer.from(sign(payload));
  const given = Buffer.from(signature);
  // Comparaison à temps constant : une comparaison naïve fuit le secret, octet
  // par octet, par le temps de réponse.
  if (expected.length !== given.length || !timingSafeEqual(expected, given)) return null;

  if (cookieUserId !== userId) return null;
  if (Number(expiresAt) <= Math.floor(Date.now() / 1000)) return null;

  return value;
}

/** Options communes : jamais lisible en JavaScript, jamais envoyé à un tiers. */
export function cookieOptions(maxAgeSeconds: number) {
  return {
    httpOnly: true,
    sameSite: 'lax' as const,
    secure: isProduction(),
    path: '/',
    maxAge: maxAgeSeconds,
  };
}

/*
  Les NOMS vivent dans `lib/cookie-names.ts`, un module sans dépendance, et
  sont réexportés ici pour que les appelants n'aient qu'un seul import. Le
  proxy, lui, n'importe que les noms : il n'a pas besoin de `node:crypto`.
*/
export {
  ACTIVE_CHILD_COOKIE,
  CHILD_LOCK_COOKIE,
  LOCALE_COOKIE,
  PARENT_UNLOCK_COOKIE,
  PASSWORD_LINK_COOKIE,
  PENDING_LINK_COOKIE,
} from '@/lib/cookie-names';

/**
 * Trente minutes. Assez pour régler un abonnement sans redemander le code à
 * chaque page ; assez court pour qu'un téléphone posé sur la table redevienne
 * fermé. Le cookie de session Supabase, lui, reste indépendant.
 */
export const PARENT_UNLOCK_SECONDS = 30 * 60;

/**
 * Un quart d'heure pour choisir un mot de passe après avoir ouvert le lien :
 * de quoi en inventer un et le noter, pas de quoi oublier l'onglet et rendre
 * l'appareil. Au-delà, on redemande un lien.
 */
export const PASSWORD_LINK_SECONDS = 15 * 60;

/** Dix minutes pour répondre à « ouvrir ce compte ? ». Ensuite, un nouveau lien. */
export const PENDING_LINK_SECONDS = 10 * 60;

/** Un mois : le choix « qui joue ? » n'a pas à être refait chaque jour. */
export const ACTIVE_CHILD_SECONDS = 30 * 24 * 60 * 60;

/**
 * Le marqueur « mode enfant engagé » vit aussi longtemps que le choix de
 * l'enfant : il ne doit pas expirer pendant que l'enfant a le téléphone. S'il
 * expire quand même, l'écran de l'enfant le repose (`mustEnterChildMode`).
 */
export const CHILD_LOCK_SECONDS = ACTIVE_CHILD_SECONDS;
