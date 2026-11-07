import sharp from 'sharp';

/**
 * RÉENCODAGE D'UNE IMAGE DÉPOSÉE.
 *
 * CE QUI A CHANGÉ, ET POURQUOI. La phase 3d retirait les métadonnées à la
 * main : on lisait la structure du JPEG, du PNG ou du WebP et on recopiait
 * tous les segments sauf ceux qui portent la position GPS, l'appareil, la date
 * et la vignette d'avant recadrage. Le code marchait et était lisible, mais il
 * avait un défaut de principe : il décidait, segment par segment, ce qui est
 * une métadonnée. Un format évolue, un segment inconnu apparaît, et la liste
 * devient fausse sans que rien ne le signale.
 *
 * Le réencodage renverse la charge. On ne retire plus ce qu'on a reconnu : on
 * DÉCODE les pixels et on en réécrit un fichier neuf. Tout ce qui n'est pas un
 * pixel disparaît par construction, y compris ce qu'on n'avait pas prévu.
 *
 * Ce que cela coûte, et qui est assumé :
 *   - une dépendance native (`sharp`, libvips) de plus à surveiller ;
 *   - une recompression : l'image n'est plus octet pour octet celle qu'on a
 *     déposée. Pour des illustrations de textes pour enfants, c'est sans
 *     conséquence ; pour un produit photo, ce serait inacceptable.
 *
 * Ce que cela apporte en plus du nettoyage :
 *   - l'ORIENTATION. Une photo prise de côté porte son orientation dans
 *     l'EXIF. L'ancien code retirait l'EXIF, donc l'image s'affichait
 *     couchée : on supprimait la donnée ET l'information utile. `rotate()`
 *     applique l'orientation aux pixels avant de la jeter ;
 *   - un fichier dont la structure ne correspond pas à son type annoncé est
 *     refusé par le décodeur, pas par notre lecture de segments.
 */

/** Les types acceptés par le seau de stockage. */
export const ALLOWED_IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;
export type AllowedImageType = (typeof ALLOWED_IMAGE_TYPES)[number];

/** Deux mégaoctets, comme la contrainte du seau et celle de la table. */
export const MAX_IMAGE_BYTES = 2_097_152;

/**
 * Trente millions de pixels en ENTRÉE.
 *
 * Une image de 30 000 × 30 000 pixels tient dans un petit fichier compressé et
 * demande des gigaoctets une fois décodée : c'est la bombe de décompression
 * classique. La borne est celle du décodeur, donc elle refuse AVANT d'allouer.
 */
const MAX_INPUT_PIXELS = 30_000_000;

/** Qualité de recompression : au-delà, le gain visuel ne se voit plus. */
const QUALITY = 82;

export interface EncodedImage {
  bytes: Uint8Array;
  width: number;
  height: number;
  mimeType: AllowedImageType;
}

export function isAllowedImageType(value: string): value is AllowedImageType {
  return (ALLOWED_IMAGE_TYPES as readonly string[]).includes(value);
}

/** Le format que le décodeur a réellement reconnu, ramené à un type MIME. */
function mimeOfFormat(format: string | undefined): AllowedImageType | null {
  if (format === 'jpeg' || format === 'jpg') return 'image/jpeg';
  if (format === 'png') return 'image/png';
  if (format === 'webp') return 'image/webp';
  return null;
}

/**
 * Réencode une image et rend un fichier sans métadonnées.
 *
 * Le type de SORTIE est celui que le décodeur a reconnu, pas celui que le
 * navigateur a annoncé. Un fichier PNG renommé en `.jpg` est donc enregistré
 * comme un PNG : la fiche et le fichier ne peuvent pas se contredire.
 *
 * Lève si le contenu n'est pas une image d'un type accepté. On ne dépose pas
 * un fichier qu'on n'a pas su décoder : le nettoyage promis n'aurait pas eu
 * lieu.
 */
export async function reencodeImage(input: Uint8Array): Promise<EncodedImage> {
  const pipeline = sharp(input, { limitInputPixels: MAX_INPUT_PIXELS, failOn: 'error' });

  const probed = await pipeline.metadata();
  const mimeType = mimeOfFormat(probed.format);

  if (!mimeType) {
    throw new Error(`Type d'image non accepté : ${probed.format ?? 'inconnu'}`);
  }

  // `rotate()` sans argument applique l'orientation EXIF aux pixels. Il doit
  // venir AVANT l'encodage, sinon l'orientation est jetée avec le reste des
  // métadonnées et l'image s'affiche couchée.
  const upright = pipeline.rotate();

  const encoder =
    mimeType === 'image/png'
      ? upright.png({ compressionLevel: 9 })
      : mimeType === 'image/webp'
        ? upright.webp({ quality: QUALITY })
        : upright.jpeg({ quality: QUALITY });

  const { data, info } = await encoder.toBuffer({ resolveWithObject: true });

  return {
    bytes: new Uint8Array(data),
    width: info.width,
    height: info.height,
    mimeType,
  };
}
