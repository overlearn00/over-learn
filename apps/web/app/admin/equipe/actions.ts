'use server';

import { redirect } from 'next/navigation';
import type { Database } from '@over-learn/db';
import { rpcErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * NOMMER ET RETIRER UN MEMBRE DE L'ÉQUIPE.
 *
 * Par ADRESSE, et seulement sur un compte qui existe déjà. On ne crée pas de
 * compte à la place de quelqu'un : il faudrait choisir son mot de passe, donc
 * le connaître.
 *
 * Le garde-fou du dernier administrateur vit en base depuis la phase 0. Il
 * lève `restrict_violation`, que `dbErrorKey` traduit en une phrase utile :
 * « nommez son successeur avant de le retirer ».
 */

const PAGE = '/admin/equipe';

type StaffRole = Database['public']['Enums']['staff_role'];

const ROLES: StaffRole[] = ['admin', 'editor', 'support', 'tutor'];

function isRole(value: unknown): value is StaffRole {
  return typeof value === 'string' && (ROLES as string[]).includes(value);
}

export async function grantStaffRoleAction(formData: FormData): Promise<void> {
  const email = String(formData.get('email') ?? '').trim();
  const role = formData.get('role');

  if (email.length === 0 || !isRole(role)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('grant_staff_role', { p_email: email, p_role: role });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.team.granted`);
}

export async function revokeStaffRoleAction(formData: FormData): Promise<void> {
  const userId = String(formData.get('user_id') ?? '');
  if (userId.length === 0) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('revoke_staff_role', { p_user_id: userId });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.team.revoked`);
}
