'use server';

import { redirect } from 'next/navigation';
import { rpcErrorKey } from '@/lib/errors';
import { getActiveChildId, requireOnboardedParent } from '@/lib/session';

const CATEGORIES = ['skin', 'hair', 'outfit', 'accessory', 'background'] as const;

/**
 * Enregistrer l'avatar.
 *
 * Aucun contrôle de déblocage ici : `set_child_avatar` refuse une pièce non
 * gagnée, une pièce inconnue et une pièce rangée dans la mauvaise catégorie.
 * Le refaire en TypeScript donnerait une règle de plus à tenir, appliquée sur
 * un client sur trois — et c'est précisément celle qu'un enfant curieux
 * essaiera de contourner.
 */
export async function saveAvatarAction(formData: FormData): Promise<void> {
  const { client, userId } = await requireOnboardedParent();
  const childId = await getActiveChildId(userId);
  if (!childId) redirect('/qui-joue');

  const avatar: Record<string, string> = {};
  for (const category of CATEGORIES) {
    const value = String(formData.get(category) ?? '');
    // Une catégorie vide veut dire « ne rien porter », et s'écrit en
    // l'omettant : stocker la chaîne vide ferait échouer la vérification.
    if (value) avatar[category] = value;
  }

  const { error } = await client.rpc('set_child_avatar', {
    p_child_id: childId,
    p_avatar: avatar,
  });

  if (error) redirect(`/enfant/avatar?e=${rpcErrorKey(error)}`);

  redirect('/enfant/avatar?ok=avatar.saved');
}

/** La réponse de l'enfant à l'avatar : un choix de la liste, jamais du texte. */
export async function replyToAvatarAction(formData: FormData): Promise<void> {
  const messageId = String(formData.get('message_id') ?? '');
  const choice = String(formData.get('choice') ?? '');

  const { client } = await requireOnboardedParent();
  await client.rpc('record_avatar_reply', { p_message_id: messageId, p_choice: choice });

  redirect('/enfant');
}
