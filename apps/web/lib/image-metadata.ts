/**
 * RETRAIT DES MÉTADONNÉES D'UNE IMAGE, et lecture de ses dimensions.
 *
 * POURQUOI CE FICHIER EXISTE. Une photo prise au téléphone porte, dans des
 * segments qu'aucun écran n'affiche : la position GPS exacte, la date et
 * l'heure, le modèle de l'appareil, son numéro de série, parfois le nom du
 * propriétaire, et une vignette qui peut montrer l'image AVANT recadrage.
 * Publier une illustration pour un texte d'enfants ne doit pas publier le
 * jardin de celui qui l'a prise.
 *
 * Aucune dépendance : lire la structure d'un JPEG, d'un PNG ou d'un WebP tient
 * en cent lignes, et une bibliothèque de traitement d'image est l'un des
 * endroits où l'on ne veut pas de code qu'on n'a pas lu.
 *
 * CE QUE CE CODE NE FAIT PAS : il ne recompresse pas et ne redimensionne pas.
 * Il retire des segments et recopie les octets de l'image. Les pixels sont
 * donc intacts — et un fichier dont on retire des segments ne peut pas devenir
 * plus gros.
 */

/** Les types acceptés par le seau de stockage. */
export const ALLOWED_IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;
export type AllowedImageType = (typeof ALLOWED_IMAGE_TYPES)[number];

/** Deux mégaoctets, comme la contrainte du seau et celle de la table. */
export const MAX_IMAGE_BYTES = 2_097_152;

export function isAllowedImageType(value: string): value is AllowedImageType {
  return (ALLOWED_IMAGE_TYPES as readonly string[]).includes(value);
}

export interface StrippedImage {
  bytes: Uint8Array;
  width: number | null;
  height: number | null;
  /** Nombre de segments de métadonnées retirés : affiché pour que ce ne soit pas une promesse en l'air. */
  removed: number;
}

// --------------------------------------------------------------------- JPEG
/**
 * Un JPEG est une suite de segments `FF xx`. On recopie tout sauf :
 *   - APP1 à APP15 (`FFE1`–`FFEF`) : EXIF, XMP, IPTC, profils divers ;
 *   - COM (`FFFE`) : le commentaire libre.
 *
 * APP0 (`FFE0`, l'en-tête JFIF) est CONSERVÉ : il porte la densité de pixels,
 * dont certains décodeurs ont besoin, et ne contient rien de personnel.
 */
function stripJpeg(input: Uint8Array): StrippedImage {
  const out: number[] = [0xff, 0xd8];
  let width: number | null = null;
  let height: number | null = null;
  let removed = 0;
  let index = 2;

  while (index < input.length - 1) {
    if (input[index] !== 0xff) {
      // Flux désynchronisé : on recopie le reste tel quel plutôt que de
      // produire un fichier illisible.
      for (let rest = index; rest < input.length; rest += 1) out.push(input[rest] as number);
      break;
    }

    const marker = input[index + 1] as number;

    // Début de l'image compressée : tout ce qui suit est recopié d'un bloc.
    if (marker === 0xda) {
      for (let rest = index; rest < input.length; rest += 1) out.push(input[rest] as number);
      break;
    }

    // Marqueurs sans charge utile.
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd9)) {
      out.push(0xff, marker);
      index += 2;
      continue;
    }

    const length = ((input[index + 2] as number) << 8) | (input[index + 3] as number);
    if (length < 2 || index + 2 + length > input.length) break;

    // Les segments SOFn portent la taille de l'image. SOF4 (0xC4), SOF8
    // (0xC8) et SOF12 (0xCC) n'en sont pas : ce sont des tables.
    const isFrameHeader =
      marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc;

    if (isFrameHeader && height === null) {
      height = ((input[index + 5] as number) << 8) | (input[index + 6] as number);
      width = ((input[index + 7] as number) << 8) | (input[index + 8] as number);
    }

    const isMetadata = (marker >= 0xe1 && marker <= 0xef) || marker === 0xfe;

    if (isMetadata) {
      removed += 1;
    } else {
      for (let byte = index; byte < index + 2 + length; byte += 1) {
        out.push(input[byte] as number);
      }
    }

    index += 2 + length;
  }

  return { bytes: new Uint8Array(out), width, height, removed };
}

// ---------------------------------------------------------------------- PNG
/**
 * Un PNG est une suite de morceaux `longueur | type | données | CRC`. On
 * recopie tout sauf les morceaux de texte et de métadonnées. Le CRC de chaque
 * morceau conservé reste valide, puisqu'on ne touche pas à son contenu.
 */
const PNG_DROPPED = new Set(['tEXt', 'zTXt', 'iTXt', 'eXIf', 'tIME', 'dSIG']);

function stripPng(input: Uint8Array): StrippedImage {
  const out: number[] = [];
  let width: number | null = null;
  let height: number | null = null;
  let removed = 0;

  for (let byte = 0; byte < 8; byte += 1) out.push(input[byte] as number);

  const view = new DataView(input.buffer, input.byteOffset, input.byteLength);
  let index = 8;

  while (index + 8 <= input.length) {
    const length = view.getUint32(index);
    const type = String.fromCharCode(
      input[index + 4] as number,
      input[index + 5] as number,
      input[index + 6] as number,
      input[index + 7] as number,
    );
    const total = 12 + length;
    if (index + total > input.length) break;

    if (type === 'IHDR') {
      width = view.getUint32(index + 8);
      height = view.getUint32(index + 12);
    }

    if (PNG_DROPPED.has(type)) {
      removed += 1;
    } else {
      for (let byte = index; byte < index + total; byte += 1) out.push(input[byte] as number);
    }

    index += total;
    if (type === 'IEND') break;
  }

  return { bytes: new Uint8Array(out), width, height, removed };
}

// --------------------------------------------------------------------- WebP
/**
 * Un WebP est un conteneur RIFF. On retire les morceaux `EXIF` et `XMP `, puis
 * on réécrit la taille annoncée dans l'en-tête — sans quoi le fichier
 * déclarerait une longueur fausse et certains décodeurs le refuseraient.
 */
function stripWebp(input: Uint8Array): StrippedImage {
  const view = new DataView(input.buffer, input.byteOffset, input.byteLength);
  const kept: number[] = [];
  let width: number | null = null;
  let height: number | null = null;
  let removed = 0;
  let index = 12;

  while (index + 8 <= input.length) {
    const type = String.fromCharCode(
      input[index] as number,
      input[index + 1] as number,
      input[index + 2] as number,
      input[index + 3] as number,
    );
    const length = view.getUint32(index + 4, true);
    // Les morceaux RIFF sont alignés sur deux octets.
    const total = 8 + length + (length % 2);
    if (index + total > input.length) break;

    if (type === 'VP8X') {
      width =
        1 +
        (((input[index + 12] as number) |
          ((input[index + 13] as number) << 8) |
          ((input[index + 14] as number) << 16)) &
          0xffffff);
      height =
        1 +
        (((input[index + 15] as number) |
          ((input[index + 16] as number) << 8) |
          ((input[index + 17] as number) << 16)) &
          0xffffff);
    }

    if (type === 'EXIF' || type === 'XMP ') {
      removed += 1;
    } else {
      for (let byte = index; byte < index + total; byte += 1) kept.push(input[byte] as number);
    }

    index += total;
  }

  const out = new Uint8Array(12 + kept.length);
  out.set(input.subarray(0, 12), 0);
  out.set(kept, 12);
  // Taille RIFF = tout ce qui suit les huit premiers octets.
  new DataView(out.buffer).setUint32(4, out.length - 8, true);

  return { bytes: out, width, height, removed };
}

/**
 * Retire les métadonnées d'une image.
 *
 * Un type inattendu n'est PAS recopié tel quel : la fonction lève. Laisser
 * passer un fichier qu'on ne sait pas nettoyer reviendrait à promettre un
 * nettoyage qu'on n'a pas fait.
 */
export function stripImageMetadata(input: Uint8Array, mimeType: string): StrippedImage {
  if (mimeType === 'image/jpeg') return stripJpeg(input);
  if (mimeType === 'image/png') return stripPng(input);
  if (mimeType === 'image/webp') return stripWebp(input);
  throw new Error(`Type d'image non nettoyable : ${mimeType}`);
}
