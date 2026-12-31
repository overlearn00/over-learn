'use server';

import { redirect } from 'next/navigation';
import { createAnonClient } from '@over-learn/db';
import {
  clearPendingLink,
  CONFIRM_LINK_PATH,
  readPendingLink,
  type PendingLink,
} from '@/lib/pending-link';
import {
  clearActiveChildId,
  getOptionalUser,
  grantPasswordLink,
  releaseChildLock,
  unlockParentArea,
} from '@/lib/session';

const FAILED = '/connexion?e=auth.confirm.failed';

/**
 * Le lien en attente, s'il est bien celui que l'écran affichait. Un second lien
 * suivi dans un autre onglet a pris sa place : on montre alors son adresse.
 */
async function displayedLink(formData: FormData): Promise<PendingLink> {
  const pending = await readPendingLink();
  if (!pending) redirect(FAILED);
  if (formData.get('ref') !== pending.ref) redirect(CONFIRM_LINK_PATH);
  return pending;
}

/**
 * Le jeton mis de côté, échangé contre une session. Par un client SANS cookies :
 * un échange refusé efface la session du client qui l'a tenté, et ce ne doit
 * jamais être celle qui est ouverte sur l'appareil.
 */
async function exchange(link: PendingLink) {
  const client = createAnonClient();
  const { data } = await client.auth.refreshSession({ refresh_token: link.refreshToken });
  return { client, session: data.session };
}

export async function continueLinkAction(formData: FormData): Promise<void> {
  const link = await displayedLink(formData);
  await clearPendingLink();

  const { session } = await exchange(link);
  if (!session || session.user.id !== link.userId) redirect(FAILED);

  const { client, userId: previousUserId } = await getOptionalUser();
  const { error } = await client.auth.setSession(session);
  if (error) redirect(FAILED);

  // Le compte remplacé n'a plus rien à dire ici : ni l'enfant qui jouait, ni le
  // marqueur de son mode enfant.
  if (previousUserId && previousUserId !== link.userId) {
    await clearActiveChildId();
    await releaseChildLock();
  }

  await unlockParentArea(link.userId);
  if (link.opensPassword) await grantPasswordLink(link.userId);

  redirect(link.next);
}

export async function cancelLinkAction(formData: FormData): Promise<void> {
  const link = await displayedLink(formData);
  await clearPendingLink();

  // La session que le lien avait ouverte n'ira nulle part : autant la fermer.
  // `local` ne touche qu'elle, pas les autres appareils de ce compte.
  const { client, session } = await exchange(link);
  if (session) await client.auth.signOut({ scope: 'local' });

  redirect(`${CONFIRM_LINK_PATH}?ok=auth.link.cancelled`);
}
