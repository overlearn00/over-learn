'use server';

import { redirect } from 'next/navigation';
import { outcomePath } from '@/lib/admin-outcome';
import { rpcErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';
import { inviteStaff, isStaffRole } from '@/lib/staff-invitation';

/**
 * INVITER ET RETIRER UN MEMBRE DE L'ÉQUIPE, depuis la page du site.
 *
 * La règle de l'invitation vit dans `lib/staff-invitation.ts`, que les
 * applications emploient aussi : elle exige la clé secrète, donc le serveur.
 *
 * Le garde-fou du dernier administrateur vit en base depuis la phase 0. Il lève
 * `restrict_violation`, que `dbErrorKey` traduit en une phrase utile :
 * « nommez son successeur avant de le retirer ».
 */

const PAGE = '/admin/equipe';

export async function inviteStaffAction(formData: FormData): Promise<void> {
  const email = String(formData.get('email') ?? '').trim();
  const role = formData.get('role');

  if (email.length === 0 || !isStaffRole(role)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);
  redirect(outcomePath(PAGE, await inviteStaff(client, { email, role })));
}

export async function revokeStaffRoleAction(formData: FormData): Promise<void> {
  const userId = String(formData.get('user_id') ?? '');
  if (userId.length === 0) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('revoke_staff_role', { p_user_id: userId });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.team.revoked`);
}
