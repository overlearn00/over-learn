'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, writeErrorKey } from '@/lib/errors';
import { isAllowedImageType, MAX_IMAGE_BYTES, reencodeImage } from '@/lib/image';
import { mediaPath, MEDIA_BUCKET } from '@/lib/media';
import { requireStaff } from '@/lib/staff';

/**
 * ENVOI D'UNE IMAGE.
 *
 * L'ordre des gestes est le sujet de ce fichier.
 *
 *   1. on vérifie le type annoncé et la taille ;
 *   2. on RÉENCODE l'image — les pixels sont décodés puis réécrits, donc tout
 *      ce qui n'est pas un pixel disparaît : position GPS, date, appareil,
 *      vignette d'avant recadrage ;
 *   3. on dépose le fichier propre ;
 *   4. on crée la fiche, en brouillon.
 *
 * Le nettoyage vient AVANT le dépôt, et c'est tout l'intérêt : une image
 * déposée puis nettoyée aurait existé, ne serait-ce qu'un instant, avec sa
 * position GPS dans un stockage dont on fabrique des adresses signées.
 *
 * Le type enregistré est celui que le DÉCODEUR a reconnu, pas celui que le
 * navigateur a annoncé : un PNG renommé en `.jpg` est donc stocké comme un
 * PNG, et la fiche ne peut pas contredire le fichier.
 *
 * Si la création de la fiche échoue, le fichier déposé est RETIRÉ. Sans cela,
 * le seau se remplirait d'images sans fiche, invisibles dans l'administration
 * et impossibles à supprimer autrement qu'à la main.
 */

const PAGE = '/admin/medias';

export async function uploadMediaAction(formData: FormData): Promise<void> {
  const file = formData.get('file');
  const alt = String(formData.get('alt') ?? '').trim();

  if (!(file instanceof File) || file.size === 0) redirect(`${PAGE}?e=admin.media.noFile`);
  if (alt.length === 0) redirect(`${PAGE}?e=admin.media.altRequired`);

  if (!isAllowedImageType(file.type)) redirect(`${PAGE}?e=admin.media.badType`);
  if (file.size > MAX_IMAGE_BYTES) redirect(`${PAGE}?e=admin.media.tooBig`);

  const { client, userId } = await requireStaff();

  const original = new Uint8Array(await file.arrayBuffer());

  let clean;
  try {
    clean = await reencodeImage(original);
  } catch {
    // Un fichier que le décodeur refuse : on ne le dépose pas. Le nettoyage
    // promis n'aurait pas eu lieu.
    redirect(`${PAGE}?e=admin.media.unreadable`);
  }

  const path = mediaPath(file.name, clean.mimeType);

  const { error: uploadError } = await client.storage
    .from(MEDIA_BUCKET)
    .upload(path, clean.bytes, { contentType: clean.mimeType, upsert: false });

  if (uploadError) redirect(`${PAGE}?e=admin.media.uploadFailed`);

  const { error } = await client.from('media').insert({
    path,
    mime_type: clean.mimeType,
    byte_size: clean.bytes.byteLength,
    width: clean.width,
    height: clean.height,
    alt: { fr: alt },
    created_by: userId,
  });

  if (error) {
    await client.storage.from(MEDIA_BUCKET).remove([path]);
    redirect(`${PAGE}?e=${dbErrorKey(error)}`);
  }

  redirect(`${PAGE}?ok=admin.media.uploaded`);
}

export async function updateMediaAltAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');
  const alt = String(formData.get('alt') ?? '').trim();

  if (alt.length === 0) redirect(`${PAGE}?e=admin.media.altRequired`);

  const { client } = await requireStaff();

  const { data: current } = await client.from('media').select('alt').eq('id', id).maybeSingle();
  if (!current) redirect(`${PAGE}?e=error.OL034`);

  const existing = (current.alt as Record<string, string> | null) ?? {};

  const refusal = writeErrorKey(
    await client
      .from('media')
      .update({ alt: { ...existing, fr: alt } })
      .eq('id', id)
      .select('id'),
  );
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  redirect(`${PAGE}?ok=admin.saved`);
}

/**
 * Suppression : la fiche ET le fichier.
 *
 * La fiche d'abord. Si elle est encore rattachée à un texte, la base la
 * détache (`on delete set null`) ; si la suppression échoue, le fichier est
 * toujours là et rien n'est perdu. L'inverse laisserait une fiche pointant un
 * fichier disparu, c'est-à-dire une image cassée dans un texte publié.
 */
export async function deleteMediaAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');

  const { client } = await requireStaff(['admin']);

  const { data: media } = await client.from('media').select('path').eq('id', id).maybeSingle();
  if (!media) redirect(`${PAGE}?e=error.OL034`);

  // Prouvée AVANT de retirer le fichier : une fiche que la base a gardée
  // pointerait sinon une image disparue.
  const refusal = writeErrorKey(await client.from('media').delete().eq('id', id).select('id'));
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  await client.storage.from(MEDIA_BUCKET).remove([media.path]);

  redirect(`${PAGE}?ok=admin.media.deleted`);
}
