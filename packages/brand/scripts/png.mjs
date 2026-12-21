/**
 * DEUX OUTILS PNG, ÉCRITS ICI PLUTÔT QU'INSTALLÉS.
 *
 * 1. `sansCanalAlpha` : Apple REFUSE une icône d'application qui porte un canal
 *    alpha. Chromium, lui, rend toujours du RGBA. Il faut donc réécrire le
 *    fichier en type de couleur 2 (RVB sans alpha). Ce n'est pas un détail de
 *    confort : c'est un rejet à la soumission.
 * 2. `ico` : une favicon `.ico` est un conteneur, et depuis Vista il accepte
 *    des PNG tels quels. Trois en-têtes, aucune recompression.
 *
 * POURQUOI PAS UNE BIBLIOTHÈQUE. `sharp` tire un binaire natif de 30 Mo, et ce
 * dépôt n'en a aucun. `zlib` est dans Node. Le code ci-dessous ne fait qu'une
 * chose, il la fait sur des fichiers que NOUS produisons (donc 8 bits, RGBA,
 * non entrelacés), et il REFUSE tout le reste au lieu de deviner.
 */
import { deflateSync, inflateSync } from 'node:zlib';

const SIGNATURE = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

function* morceaux(png) {
  if (!png.subarray(0, 8).equals(SIGNATURE)) throw new Error('Ce fichier n’est pas un PNG.');
  let i = 8;
  while (i < png.length) {
    const taille = png.readUInt32BE(i);
    const type = png.toString('ascii', i + 4, i + 8);
    yield { type, data: png.subarray(i + 8, i + 8 + taille) };
    i += 12 + taille;
  }
}

const CRC = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c;
  }
  return (buf) => {
    let c = -1;
    for (const octet of buf) c = table[(c ^ octet) & 0xff] ^ (c >>> 8);
    return (c ^ -1) >>> 0;
  };
})();

function morceau(type, data) {
  const entete = Buffer.alloc(8);
  entete.writeUInt32BE(data.length, 0);
  entete.write(type, 4, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(CRC(Buffer.concat([entete.subarray(4), data])), 0);
  return Buffer.concat([entete, data, crc]);
}

const pred = (a, b, c) => {
  const p = a + b - c;
  const [pa, pb, pc] = [Math.abs(p - a), Math.abs(p - b), Math.abs(p - c)];
  return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
};

/**
 * LES PIXELS D'UN PNG, DÉFILTRÉS — la moitié de travail que les deux
 * conversions ci-dessous partagent.
 *
 * Extraite de `sansCanalAlpha` le jour où `avecCanalAlpha` a dû faire le
 * chemin inverse : deux boucles de défiltrage dans le même fichier, c'est une
 * seule qui se corrige et l'autre qui garde le défaut.
 */
function pixelsDe(png, typeAttendu, parPixel) {
  let entete = null;
  const donnees = [];
  for (const m of morceaux(png)) {
    if (m.type === 'IHDR') entete = m.data;
    else if (m.type === 'IDAT') donnees.push(m.data);
  }
  if (!entete) throw new Error('PNG sans IHDR.');
  const largeur = entete.readUInt32BE(0);
  const hauteur = entete.readUInt32BE(4);
  const profondeur = entete[8];
  const typeCouleur = entete[9];
  const entrelacement = entete[12];
  if (profondeur !== 8 || typeCouleur !== typeAttendu || entrelacement !== 0) {
    throw new Error(
      `PNG attendu en 8 bits type ${typeAttendu} non entrelacé, reçu profondeur ` +
        `${profondeur}, type ${typeCouleur}, entrelacement ${entrelacement}.`,
    );
  }

  const brut = inflateSync(Buffer.concat(donnees));
  const ligne = largeur * parPixel;
  const pixels = Buffer.alloc(hauteur * ligne);
  let lu = 0;
  for (let y = 0; y < hauteur; y++) {
    const filtre = brut[lu++];
    const depart = y * ligne;
    for (let x = 0; x < ligne; x++) {
      const brute = brut[lu + x];
      const a = x >= parPixel ? pixels[depart + x - parPixel] : 0;
      const b = y > 0 ? pixels[depart - ligne + x] : 0;
      const c = y > 0 && x >= parPixel ? pixels[depart - ligne + x - parPixel] : 0;
      const valeur =
        filtre === 0
          ? brute
          : filtre === 1
            ? brute + a
            : filtre === 2
              ? brute + b
              : filtre === 3
                ? brute + ((a + b) >> 1)
                : filtre === 4
                  ? brute + pred(a, b, c)
                  : (() => {
                      throw new Error(`Filtre PNG inconnu : ${filtre}`);
                    })();
      pixels[depart + x] = valeur & 0xff;
    }
    lu += ligne;
  }
  return { entete, largeur, hauteur, pixels, ligne };
}

/** Réassemble un PNG à partir de pixels bruts, en filtre « aucun ». */
function reassembler(entete, nouveauType, hauteur, sortieLigne, ecrireLigne) {
  const sortie = Buffer.alloc(hauteur * (sortieLigne + 1));
  for (let y = 0; y < hauteur; y++) {
    sortie[y * (sortieLigne + 1)] = 0; // filtre « aucun »
    ecrireLigne(sortie, y, y * (sortieLigne + 1) + 1);
  }
  const nouvelEntete = Buffer.from(entete);
  nouvelEntete[9] = nouveauType;
  return Buffer.concat([
    SIGNATURE,
    morceau('IHDR', nouvelEntete),
    morceau('IDAT', deflateSync(sortie, { level: 9 })),
    morceau('IEND', Buffer.alloc(0)),
  ]);
}

/** Réécrit un PNG RGBA 8 bits en PNG RVB 8 bits, sans canal alpha. */
export function sansCanalAlpha(png) {
  // Chromium rend DÉJÀ du RVB quand la page est entièrement opaque : il n'y a
  // alors rien à réécrire, et le refaire ne ferait que recompresser. Le
  // contrôle reste utile — il dit que le fichier est bien sans alpha.
  if (typeDeCouleur(png) === 2) return png;

  const { entete, largeur, hauteur, pixels, ligne } = pixelsDe(png, 6, 4);

  // Un canal alpha partiel deviendrait une couleur fausse une fois retiré : on
  // refuse plutôt que d'aplatir en silence sur un fond qu'on aurait choisi seul.
  for (let i = 3; i < pixels.length; i += 4) {
    if (pixels[i] !== 255) {
      throw new Error('Cette image a des pixels translucides : elle ne peut pas perdre son alpha.');
    }
  }

  return reassembler(entete, 2, hauteur, largeur * 3, (sortie, y, debut) => {
    for (let x = 0; x < largeur; x++) {
      const de = y * ligne + x * 4;
      const vers = debut + x * 3;
      sortie[vers] = pixels[de];
      sortie[vers + 1] = pixels[de + 1];
      sortie[vers + 2] = pixels[de + 2];
    }
  });
}

/**
 * Réécrit un PNG RVB 8 bits en PNG RGBA 8 bits, canal alpha opaque partout.
 *
 * POURQUOI ON AJOUTE UN CANAL QUI NE SERT À RIEN. Parce que Google l'exige
 * pour l'icône d'une fiche Play : « 32-bit PNG (with alpha) » (page d'aide
 * 9866151, consultée le 2026-12-22) — là où Apple REFUSE le même canal sur la
 * sienne. Chromium, lui, rend du RVB dès que la page est opaque, ce que notre
 * tuile est toujours. Sans cette fonction, l'icône Play sortirait en 24 bits :
 * un fichier que Play accepte peut-être, contre une exigence écrite qui dit
 * non. On rend ce que la page demande, et on le vérifie.
 *
 * L'image ne change pas d'un pixel : l'alpha vaut 255 partout.
 */
export function avecCanalAlpha(png) {
  if (typeDeCouleur(png) === 6) return png;

  const { entete, largeur, hauteur, pixels, ligne } = pixelsDe(png, 2, 3);

  return reassembler(entete, 6, hauteur, largeur * 4, (sortie, y, debut) => {
    for (let x = 0; x < largeur; x++) {
      const de = y * ligne + x * 3;
      const vers = debut + x * 4;
      sortie[vers] = pixels[de];
      sortie[vers + 1] = pixels[de + 1];
      sortie[vers + 2] = pixels[de + 2];
      sortie[vers + 3] = 0xff;
    }
  });
}

/** Le type de couleur d'un PNG (2 = RVB, 6 = RGBA) — pour le vérifier, pas le supposer. */
export function typeDeCouleur(png) {
  for (const m of morceaux(png)) if (m.type === 'IHDR') return m.data[9];
  throw new Error('PNG sans IHDR.');
}

/** Un `.ico` qui contient les PNG tels quels, un par taille. */
export function ico(images) {
  const entete = Buffer.alloc(6);
  entete.writeUInt16LE(0, 0);
  entete.writeUInt16LE(1, 2);
  entete.writeUInt16LE(images.length, 4);
  const entrees = [];
  let decalage = 6 + images.length * 16;
  for (const { taille, png } of images) {
    const e = Buffer.alloc(16);
    e[0] = taille >= 256 ? 0 : taille;
    e[1] = taille >= 256 ? 0 : taille;
    e.writeUInt16LE(1, 4); // plans
    e.writeUInt16LE(32, 6); // bits par pixel
    e.writeUInt32LE(png.length, 8);
    e.writeUInt32LE(decalage, 12);
    decalage += png.length;
    entrees.push(e);
  }
  return Buffer.concat([entete, ...entrees, ...images.map((i) => i.png)]);
}
