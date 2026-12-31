import { createHash, randomUUID } from 'node:crypto';
import { cookies } from 'next/headers';
import {
  cookieOptions,
  PENDING_LINK_COOKIE,
  PENDING_LINK_SECONDS,
  seal,
  unseal,
} from '@/lib/signed-cookie';

/**
 * UN LIEN VÉRIFIÉ, EN ATTENTE D'UN OUI (ADR 0096).
 *
 * Un lien reçu par courriel dit quel compte il ouvre, pas que la personne qui
 * l'ouvre en est la propriétaire. `/auth/callback` le vérifie, met de côté ce
 * qu'il ouvre, et `/auth/confirmer` montre l'adresse du compte. La session en
 * cours n'est touchée qu'après un « Continuer ».
 *
 * Mis de côté dans un cookie plutôt que dans l'adresse ou dans la page : aucun
 * jeton ne reste dans l'historique du navigateur, et aucun script ne le lit.
 */
export const CONFIRM_LINK_PATH = '/auth/confirmer';

/**
 * Le cookie n'appartient encore à aucune session : c'est tout l'objet de
 * l'écran. Sa signature le lie donc à son usage et non à un compte.
 */
const SUBJECT = 'pending-link';

export interface PendingLink {
  /**
   * Tiré au hasard à chaque lien, et recopié dans le formulaire : l'accord vaut
   * pour l'adresse affichée, pas pour un second lien suivi entre-temps dans un
   * autre onglet.
   */
  ref: string;
  /** Empreinte du lien suivi, jamais le lien : elle reconnaît sa réouverture. */
  source: string;
  userId: string;
  email: string;
  refreshToken: string;
  /** Le lien donne-t-il le droit de choisir un mot de passe ? Décidé par GoTrue. */
  opensPassword: boolean;
  next: string;
}

export function linkFingerprint(token: string): string {
  return createHash('sha256').update(token).digest('base64url');
}

/** Le cookie ne part que vers les écrans qui s'en servent. */
export function pendingLinkCookieOptions() {
  return { ...cookieOptions(PENDING_LINK_SECONDS), path: '/auth' };
}

export function sealPendingLink(link: Omit<PendingLink, 'ref'>): string {
  const value = Buffer.from(JSON.stringify({ ref: randomUUID(), ...link })).toString('base64url');
  return seal(value, SUBJECT, PENDING_LINK_SECONDS);
}

export async function readPendingLink(): Promise<PendingLink | null> {
  const store = await cookies();
  const value = unseal(store.get(PENDING_LINK_COOKIE)?.value, SUBJECT);
  // Signé par nous : ce qui est lu ici est ce que `sealPendingLink` a écrit.
  return value
    ? (JSON.parse(Buffer.from(value, 'base64url').toString('utf8')) as PendingLink)
    : null;
}

export async function clearPendingLink(): Promise<void> {
  const store = await cookies();
  store.delete({ name: PENDING_LINK_COOKIE, path: '/auth' });
}
