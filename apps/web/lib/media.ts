import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';
import type { ContentStatus } from '@/lib/admin';

/**
 * LES IMAGES.
 *
 * Le seau de stockage est PRIVÉ. Les clients ne lisent donc pas par URL
 * publique mais par URL signée, produite ici, côté serveur. Deux conséquences
 * voulues :
 *
 *   - une image en brouillon n'est pas lisible, même par quelqu'un qui
 *     devinerait son chemin. La politique de lecture du seau n'ouvre que les
 *     fichiers dont la fiche est publiée, et la signature ne contourne pas la
 *     RLS : elle est demandée avec la session du visiteur ;
 *   - les adresses expirent. Une image ne se partage pas hors du produit sans
 *     y revenir, ce qui est exactement ce qu'on veut d'un contenu pour
 *     enfants.
 */

export const MEDIA_BUCKET = 'media';

/** Une heure : assez pour lire un texte, trop court pour circuler. */
const SIGNED_URL_SECONDS = 3600;

export interface MediaItem {
  id: string;
  path: string;
  mimeType: string;
  byteSize: number;
  width: number | null;
  height: number | null;
  alt: unknown;
  status: ContentStatus;
}

function toMedia(row: {
  id: string;
  path: string;
  mime_type: string;
  byte_size: number;
  width: number | null;
  height: number | null;
  alt: unknown;
  status: ContentStatus;
}): MediaItem {
  return {
    id: row.id,
    path: row.path,
    mimeType: row.mime_type,
    byteSize: row.byte_size,
    width: row.width,
    height: row.height,
    alt: row.alt,
    status: row.status,
  };
}

export function mediaAlt(media: MediaItem, locale: Locale): string {
  const byLang = media.alt as Record<string, string> | null;
  return byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? '';
}

/**
 * Toutes les fiches, brouillons compris.
 *
 * Comme ailleurs, aucun filtre sur le statut n'est écrit ici : c'est la
 * politique `media_write_staff` qui, parce qu'elle couvre aussi le SELECT,
 * rend les brouillons à l'équipe et à elle seule.
 */
export async function listMedia(client: SupabaseClient): Promise<MediaItem[]> {
  const { data } = await client
    .from('media')
    .select('id, path, mime_type, byte_size, width, height, alt, status')
    .order('created_at', { ascending: false })
    .limit(200);

  return (data ?? []).map(toMedia);
}

export async function getMedia(client: SupabaseClient, id: string): Promise<MediaItem | null> {
  const { data } = await client
    .from('media')
    .select('id, path, mime_type, byte_size, width, height, alt, status')
    .eq('id', id)
    .maybeSingle();

  return data ? toMedia(data) : null;
}

/**
 * L'adresse signée d'une image, ou `null`.
 *
 * `null` n'est pas une erreur à masquer : c'est le cas normal pour une image
 * dont la fiche n'est pas publiée et que le visiteur n'a pas le droit de lire.
 * Les écrans doivent donc savoir ne rien afficher plutôt que montrer une image
 * cassée.
 */
export async function signedMediaUrl(client: SupabaseClient, path: string): Promise<string | null> {
  const { data } = await client.storage
    .from(MEDIA_BUCKET)
    .createSignedUrl(path, SIGNED_URL_SECONDS);
  return data?.signedUrl ?? null;
}

/** Les adresses signées de plusieurs images, en une passe. */
export async function signedMediaUrls(
  client: SupabaseClient,
  paths: string[],
): Promise<Map<string, string>> {
  const found = new Map<string, string>();
  if (paths.length === 0) return found;

  const { data } = await client.storage
    .from(MEDIA_BUCKET)
    .createSignedUrls(paths, SIGNED_URL_SECONDS);

  for (const entry of data ?? []) {
    if (entry.signedUrl && entry.path) found.set(entry.path, entry.signedUrl);
  }

  return found;
}

/**
 * Un chemin de fichier, construit depuis le nom d'origine.
 *
 * Le nom d'origine n'est PAS repris tel quel : « Photo de Léa (2).JPG »
 * contient une majuscule, des espaces, des parenthèses, un accent et un
 * prénom. Les trois premiers cassent une adresse, le quatrième est une donnée
 * personnelle qui n'a rien à faire dans un chemin public.
 */
export function mediaPath(originalName: string, mimeType: string): string {
  const extension = mimeType === 'image/png' ? 'png' : mimeType === 'image/webp' ? 'webp' : 'jpg';

  const base = originalName
    .normalize('NFD')
    .replaceAll(/[̀-ͯ]/gu, '')
    .toLowerCase()
    .replaceAll(/\.[a-z0-9]+$/gu, '')
    .replaceAll(/[^a-z0-9]+/gu, '-')
    .replaceAll(/^-+|-+$/gu, '')
    .slice(0, 48);

  const stem = base.length > 0 ? base : 'image';
  // Un suffixe aléatoire : deux envois du même fichier ne doivent pas
  // s'écraser l'un l'autre en silence.
  const suffix = Math.random().toString(36).slice(2, 8);

  return `${stem}-${suffix}.${extension}`;
}
