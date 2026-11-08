'use server';

import { redirect } from 'next/navigation';
import { createServiceClient, type Database } from '@over-learn/db';
import { appUrl } from '@/lib/env';
import { authErrorKey, rpcErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * INVITER ET RETIRER UN MEMBRE DE L'ÉQUIPE.
 *
 * Par ADRESSE, et sans jamais choisir le mot de passe de quelqu'un. L'invitation
 * envoie un lien ; la personne pose son mot de passe elle-même, puis inscrit son
 * second facteur. Nous ne connaissons ni l'un ni l'autre.
 *
 * Pourquoi l'invitation vit côté SERVEUR. `auth.admin.inviteUserByEmail` est une
 * fonction d'administration de GoTrue : elle exige la clé secrète, celle qui
 * contourne la RLS. Cette clé ne quitte pas le serveur — `createServiceClient()`
 * refuse de s'exécuter dans un navigateur, et la clé n'a pas de préfixe
 * `NEXT_PUBLIC_`, donc Next ne peut pas l'inclure dans un bundle client.
 *
 * Pourquoi le rôle est ensuite attribué avec la session de l'ADMINISTRATEUR et
 * non avec la clé secrète : `grant_staff_role` vérifie `is_staff(['admin'])`, et
 * le trigger d'audit inscrit `auth.uid()` comme auteur. Passer par la clé
 * secrète ferait disparaître le nom de l'auteur du journal, et c'est justement
 * ce qu'on veut y lire.
 *
 * Le garde-fou du dernier administrateur vit en base depuis la phase 0. Il lève
 * `restrict_violation`, que `dbErrorKey` traduit en une phrase utile :
 * « nommez son successeur avant de le retirer ».
 */

const PAGE = '/admin/equipe';

type StaffRole = Database['public']['Enums']['staff_role'];

const ROLES: StaffRole[] = ['admin', 'editor', 'support', 'tutor'];

/**
 * Codes rendus par GoTrue quand l'adresse est DÉJÀ connue. Ce n'est pas un
 * échec : la personne a déjà un compte — parent de son côté, ou membre retiré
 * autrefois. Il n'y a rien à lui envoyer, seulement un rôle à lui donner.
 */
const ALREADY_KNOWN = new Set(['email_exists', 'user_already_exists']);

function isRole(value: unknown): value is StaffRole {
  return typeof value === 'string' && (ROLES as string[]).includes(value);
}

/**
 * Où atterrit la personne invitée.
 *
 * Le lien ouvre une session, donc l'écran du mot de passe peut l'exiger. Une
 * fois le mot de passe posé, `/apres-connexion` voit un rôle sans second
 * facteur et l'emmène sur `/admin/securite` : le parcours va du courriel au
 * second facteur sans que personne ait à copier une URL.
 */
function invitationTarget(): string {
  return `${appUrl()}/auth/callback?next=${encodeURIComponent('/nouveau-mot-de-passe')}`;
}

export async function inviteStaffAction(formData: FormData): Promise<void> {
  const email = String(formData.get('email') ?? '').trim();
  const role = formData.get('role');

  if (email.length === 0 || !isRole(role)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);

  const service = createServiceClient();
  const { error: inviteError } = await service.auth.admin.inviteUserByEmail(email, {
    redirectTo: invitationTarget(),
  });

  const alreadyKnown = inviteError !== null && ALREADY_KNOWN.has(inviteError.code ?? '');

  if (inviteError && !alreadyKnown) redirect(`${PAGE}?e=${authErrorKey(inviteError)}`);

  // L'invitation a créé le compte : `grant_staff_role` trouve donc l'adresse.
  // Si l'attribution échouait malgré tout, le compte invité resterait sans
  // rôle — sans aucun droit, donc, et l'écran le dirait. On ne le supprime pas :
  // ce peut être une famille déjà installée.
  const { error } = await client.rpc('grant_staff_role', { p_email: email, p_role: role });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=${alreadyKnown ? 'admin.team.granted' : 'admin.team.invited'}`);
}

export async function revokeStaffRoleAction(formData: FormData): Promise<void> {
  const userId = String(formData.get('user_id') ?? '');
  if (userId.length === 0) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('revoke_staff_role', { p_user_id: userId });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.team.revoked`);
}
