'use server';

import { redirect } from 'next/navigation';
import type { SupabaseClient } from '@over-learn/db';
import { isStatus, type ContentStatus } from '@/lib/admin';
import { rpcErrorKey, writeErrorKey } from '@/lib/errors';
import { internalPath } from '@/lib/safe-next';
import { requireStaff } from '@/lib/staff';

/**
 * CHANGEMENTS DE STATUT ET RESTAURATIONS.
 *
 * Ces actions n'embarquent AUCUNE règle : elles écrivent le statut demandé et
 * laissent la base refuser. C'est volontaire, et c'est la règle du projet —
 * la garde de transition, le contrôle du rôle et le contrôle de complétude
 * vivent dans Postgres, donc iOS et Android les auront sans les réécrire.
 *
 * Ce que l'écran fait en plus, c'est traduire le refus : un `OL031` devient
 * une phrase que l'équipe éditoriale peut lire.
 */

type Entity =
  | 'exercise'
  | 'text'
  | 'lesson'
  | 'theme'
  | 'badge'
  | 'avatar_item'
  | 'media'
  | 'faq_item'
  | 'plan';

/**
 * Ajoute un paramètre à un chemin de retour qui en porte peut-être déjà.
 *
 * Les listes gardent leur filtre dans l'URL, donc le chemin de retour vaut
 * souvent `/admin/exercices?statut=draft`. Y coller `?ok=…` produirait deux
 * points d'interrogation, et le message de confirmation ne s'afficherait
 * jamais — un bug silencieux, puisque l'action aurait bien réussi.
 */
function withQuery(path: string, key: string, value: string): string {
  return `${path}${path.includes('?') ? '&' : '?'}${key}=${value}`;
}

function isEntity(value: unknown): value is Entity {
  return (
    value === 'exercise' ||
    value === 'text' ||
    value === 'lesson' ||
    value === 'theme' ||
    value === 'badge' ||
    value === 'avatar_item' ||
    value === 'media' ||
    value === 'faq_item' ||
    value === 'plan'
  );
}

/**
 * Écriture du statut : `null` quand elle a eu lieu, sinon la clé du refus. Le
 * client typé exige un nom de table littéral, et c'est tant mieux : la liste
 * des tables administrables reste explicite.
 */
async function writeStatus(
  client: SupabaseClient,
  entity: Entity,
  id: string,
  status: ContentStatus,
): Promise<string | null> {
  switch (entity) {
    case 'exercise':
      return writeErrorKey(
        await client.from('exercises').update({ status }).eq('id', id).select('id'),
      );
    case 'text':
      return writeErrorKey(await client.from('texts').update({ status }).eq('id', id).select('id'));
    case 'lesson':
      return writeErrorKey(
        await client.from('lessons').update({ status }).eq('id', id).select('id'),
      );
    case 'theme':
      return writeErrorKey(
        await client.from('themes').update({ status }).eq('slug', id).select('slug'),
      );
    case 'avatar_item':
      return writeErrorKey(
        await client.from('avatar_items').update({ status }).eq('key', id).select('key'),
      );
    case 'media':
      return writeErrorKey(await client.from('media').update({ status }).eq('id', id).select('id'));
    case 'faq_item':
      return writeErrorKey(
        await client.from('faq_items').update({ status }).eq('id', id).select('id'),
      );
    case 'badge':
      return writeErrorKey(
        await client.from('badges').update({ status }).eq('code', id).select('code'),
      );
    // Une formule n'a pas de statut de publication : elle est en vente ou non.
    case 'plan':
      return 'error.generic';
  }
}

export async function changeStatusAction(formData: FormData): Promise<void> {
  const entity = formData.get('entity');
  const id = String(formData.get('id') ?? '');
  const status = formData.get('status');
  const back = internalPath(formData.get('next'), '/admin');

  if (!isEntity(entity) || !isStatus(status) || id.length === 0) {
    redirect(withQuery(back, 'e', 'error.generic'));
  }

  const { client } = await requireStaff();
  const refusal = await writeStatus(client, entity, id, status);
  if (refusal) redirect(withQuery(back, 'e', refusal));

  redirect(withQuery(back, 'ok', 'admin.statusChanged'));
}

export async function restoreRevisionAction(formData: FormData): Promise<void> {
  const entity = formData.get('entity');
  const id = String(formData.get('id') ?? '');
  const revision = Number(formData.get('revision') ?? 0);
  const back = internalPath(formData.get('next'), '/admin');

  if (
    (entity !== 'exercise' && entity !== 'text' && entity !== 'lesson') ||
    id.length === 0 ||
    !Number.isInteger(revision)
  ) {
    redirect(withQuery(back, 'e', 'error.generic'));
  }

  const { client } = await requireStaff();
  const { error } = await client.rpc('restore_content_revision', {
    p_entity_type: entity,
    p_entity_id: id,
    p_revision: revision,
  });

  if (error) redirect(withQuery(back, 'e', rpcErrorKey(error)));

  redirect(withQuery(back, 'ok', 'admin.history.restored'));
}

/**
 * SUPPRIMER CE QUI N'A SERVI À PERSONNE.
 *
 * Aucune règle ici non plus : `delete_content` vérifie le rôle, relit le motif
 * et refuse avec OL065 s'il y en a un. L'écran grise déjà le bouton quand la
 * base dirait non — mais un formulaire forgé ne passe pas davantage.
 *
 * Le retour part vers la LISTE et non vers la fiche : la fiche n'existe plus.
 */
export async function deleteContentAction(formData: FormData): Promise<void> {
  const entity = formData.get('entity');
  const id = String(formData.get('id') ?? '');
  const back = internalPath(formData.get('next'), '/admin');

  if (!isEntity(entity) || id.length === 0) {
    redirect(withQuery(back, 'e', 'error.generic'));
  }

  const { client } = await requireStaff();
  const { error } = await client.rpc('delete_content', { p_entity: entity, p_id: id });

  if (error) redirect(withQuery(back, 'e', rpcErrorKey(error)));

  redirect(withQuery(back, 'ok', 'admin.deleted'));
}

/** Une alerte de paiement traitée à la main, chez Stripe. La base l'inscrit au journal. */
export async function closeBillingAlertAction(formData: FormData): Promise<void> {
  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('close_billing_alert', {
    p_id: String(formData.get('id') ?? ''),
  });
  redirect(error ? `/admin?e=${rpcErrorKey(error)}` : '/admin?ok=admin.billing.alert.closed');
}
