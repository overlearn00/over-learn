'use server';

import { redirect } from 'next/navigation';
import { requireUnlockedParent } from '@/lib/session';

/** Tout marquer comme lu. La fonction en base ne touche que `read_at`. */
export async function markNotificationsReadAction(): Promise<void> {
  const { client } = await requireUnlockedParent('/espace-parent/messages');
  await client.rpc('mark_notifications_read');
  redirect('/espace-parent/messages');
}

/**
 * Canal dans l'application : le seul réglage de notification offert au parent
 * pour l'instant. Le courriel viendra avec un vrai expéditeur ; promettre un
 * courriel qui finit en indésirables ne rend service à personne.
 */
export async function setNotificationPrefsAction(formData: FormData): Promise<void> {
  // La case du projet porte value="1" : comparer à « on » la croirait
  // toujours décochée.
  const inApp = formData.get('in_app') === '1';
  const { client, userId } = await requireUnlockedParent('/espace-parent/messages');

  await client
    .from('parents')
    .update({ notification_prefs: { in_app: inApp, email: false } })
    .eq('id', userId);

  redirect('/espace-parent/messages?ok=common.saved');
}
