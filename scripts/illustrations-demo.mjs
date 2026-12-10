#!/usr/bin/env node
/**
 * LES ILLUSTRATIONS DE DÉMONSTRATION — dessinées depuis les tokens, jamais
 * téléchargées.
 *
 * POURQUOI CE FICHIER EXISTE. La base de Recette ne portait AUCUNE ressource
 * illustrée : une capture de l'écran de lecture (lot L, Android) montrait donc
 * l'absence de l'illustration et non l'illustration. Ibrahima a tranché le
 * 2026-12-10 : on pose une donnée de démonstration maintenant, on la remplacera
 * par du contenu d'Aïda. Voir `docs/brief-d1-demo-illustree.md`.
 *
 * POURQUOI RIEN N'EST TÉLÉCHARGÉ. Une image venue d'une banque d'images, d'un
 * modèle génératif tiers ou d'un dépôt arrive sans licence écrite. Dans une
 * application destinée à des enfants, cela ne se rattrape pas après coup. Ces
 * trois dessins sont donc ÉCRITS ICI : des disques et des rectangles arrondis,
 * dans les couleurs de la charte v2, résolues depuis `tokens.json` par la même
 * chaîne que le logo (`packages/brand/couleurs.mjs`). Aucune couleur n'est
 * recopiée : changer `lilas` dans les tokens change les trois images.
 *
 * POURQUOI PAS DE SVG DANS LE SEAU. Le seau « media » n'accepte que
 * `image/jpeg`, `image/png` et `image/webp` (migration `20261107150200`), et la
 * contrainte `media_path_format` exige l'une de ces extensions. Le SVG reste
 * donc la SOURCE LISIBLE, versionnée dans `docs/design/illustrations-demo/`,
 * et le PNG est le livrable, versionné dans `supabase/demo-media/`.
 *
 * POURQUOI PAS DE NAVIGATEUR POUR RASTÉRISER. `packages/brand/scripts/
 * rendus.mjs` passe par Chromium, ce qui est juste pour une icône d'application
 * (polices, dégradés). Ici le dessin n'est que des disques et des rectangles :
 * une dizaine de lignes de test d'appartenance suffisent, et la machine
 * d'Ibrahima n'a pas à lancer un navigateur pour trois images. Le rendu se fait
 * en suréchantillonnage 3× puis moyenne, ce qui donne les bords lissés.
 *
 * POURQUOI PAS DE CORAIL. « Un seul accent par écran : le corail habille le
 * bouton qui fait avancer, et lui seul. » Une illustration en corail à côté du
 * bouton « continuer » ferait deux accents. Les trois dessins tiennent donc sur
 * l'indigo, le lilas et l'or.
 *
 * POURQUOI AUCUN TEXTE DANS LES IMAGES. Un mot dessiné dans une image ne se
 * traduit pas et ne se lit pas à voix haute. La description accessible vit dans
 * `media.alt`, en JSONB par langue, et c'est la seule place juste.
 *
 * Usage :
 *   node scripts/illustrations-demo.mjs           — (re)génère SVG et PNG
 *   node scripts/illustrations-demo.mjs --check   — vérifie la dérive des SVG
 */
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { deflateSync } from 'node:zlib';
import { semanticColors } from '../packages/design-tokens/scripts/lib.mjs';

const RACINE = path.resolve(import.meta.dirname, '..');
const SOURCES_SVG = path.join(RACINE, 'docs/design/illustrations-demo');
const LIVRABLES_PNG = path.join(RACINE, 'supabase/demo-media/demo');

/** Le facteur de suréchantillonnage. 3 suffit : les formes sont grandes. */
const SUR = 3;

// ===========================================================================
// LES COULEURS, RÉSOLUES — jamais recopiées.
//
// Les tokens sémantiques du mode clair, et eux seuls : une illustration de
// contenu ne touche pas aux primitives (règle des trois couches). Le mode
// sombre n'a pas sa variante ici, et c'est voulu — une illustration est un
// contenu, pas une surface : l'écran de lecture la pose sur une carte, dans les
// deux thèmes, comme il le fera des images d'Aïda.
// ===========================================================================
const PALETTE = semanticColors('light');

function couleur(cle) {
  const valeur = PALETTE[cle];
  if (!valeur) throw new Error(`Token sémantique absent en mode clair : ${cle}`);
  if (!/^.[0-9a-fA-F]{6}$/.test(valeur)) {
    throw new Error(
      `Le token ${cle} vaut « ${valeur} » : une illustration opaque a besoin d'une ` +
        `couleur pleine sur six chiffres, pas d'une couleur translucide.`,
    );
  }
  return valeur;
}

/** Les trois octets d'une couleur de token. */
function octets(cle) {
  const v = couleur(cle);
  return [
    Number.parseInt(v.slice(1, 3), 16),
    Number.parseInt(v.slice(3, 5), 16),
    Number.parseInt(v.slice(5, 7), 16),
  ];
}

// ===========================================================================
// LES TROIS DESSINS.
//
// Chacun est une liste de formes, dans l'ordre de pose. Deux lecteurs s'en
// servent : l'émetteur SVG (source lisible) et le rendu matriciel (livrable).
// Une seule description pour les deux : un SVG et un PNG qui divergeraient
// seraient deux images, et la source ne prouverait plus rien.
//
// LES TROIS PROPORTIONS SONT DIFFÉRENTES EXPRÈS (16/9, 1/1, 3/4) : une
// illustration unique ne dirait pas si la mise en page de l'écran de lecture
// tient avec une image haute comme avec une image large.
// ===========================================================================

/** Le prix au kilo : des étiquettes de rayon et trois pièces. */
function budgetCourses() {
  const formes = [];
  // Les étiquettes : six rectangles arrondis de largeurs inégales, alignés sur
  // le bord intérieur. Inégales parce qu'un rayon n'est pas une grille.
  const largeurs = [760, 560, 680, 440, 620, 500];
  largeurs.forEach((l, i) => {
    formes.push({
      type: 'rect',
      x: 120,
      y: 150 + i * 105,
      w: l,
      h: 62,
      rayon: 31,
      couleur: i % 2 === 0 ? 'brand.primary' : 'track.fill-alt',
    });
  });
  // Trois pièces, de la plus grande à la plus petite : ce qui reste quand on a
  // comparé.
  [
    [1180, 300, 150],
    [1380, 500, 110],
    [1230, 640, 78],
  ].forEach(([cx, cy, r]) => {
    formes.push({ type: 'disque', cx, cy, r, couleur: 'surface.celebrate' });
  });
  return { nom: 'budget-courses', largeur: 1600, hauteur: 900, fond: 'surface.page', formes };
}

/** Vingt-cinq disques sur cent : un pourcentage qui se compte à l'œil. */
function pourcentages() {
  const formes = [];
  const marge = 140;
  const pas = (1200 - 2 * marge) / 9;
  for (let ligne = 0; ligne < 10; ligne += 1) {
    for (let colonne = 0; colonne < 10; colonne += 1) {
      // Les vingt-cinq premiers, lus comme on lit : de gauche à droite, de haut
      // en bas. Un bloc carré de 5 × 5 serait plus joli et dirait autre chose.
      const rempli = ligne * 10 + colonne < 25;
      formes.push({
        type: 'disque',
        cx: marge + colonne * pas,
        cy: marge + ligne * pas,
        r: rempli ? 38 : 28,
        couleur: rempli ? 'brand.primary' : 'surface.brand-subtle',
      });
    }
  }
  return { nom: 'pourcentages', largeur: 1200, hauteur: 1200, fond: 'surface.page', formes };
}

/** Une moyenne : des barres inégales et le trait qui les traverse. */
function climatMoyennes() {
  const formes = [];
  const hauteurs = [430, 700, 560, 940, 650, 820, 490];
  const base = 1460;
  const largeurBarre = 112;
  const ecart = 150;
  // Centré : six écarts plus une barre, le reste partagé en deux.
  const depart = (1200 - (6 * 150 + 112)) / 2;
  hauteurs.forEach((h, i) => {
    formes.push({
      type: 'rect',
      x: depart + i * ecart,
      y: base - h,
      w: largeurBarre,
      h,
      rayon: 56,
      couleur: i === 3 ? 'brand.primary' : 'track.fill-alt',
    });
  });
  // Le trait de la moyenne, posé par-dessus : c'est lui le sujet.
  const moyenne = hauteurs.reduce((a, b) => a + b, 0) / hauteurs.length;
  formes.push({
    type: 'rect',
    x: 60,
    y: base - moyenne - 11,
    w: 1080,
    h: 22,
    rayon: 11,
    couleur: 'text.primary',
  });
  // Le soleil, en haut : le texte parle de températures.
  formes.push({ type: 'disque', cx: 920, cy: 300, r: 130, couleur: 'surface.celebrate' });
  return { nom: 'climat-moyennes', largeur: 1200, hauteur: 1600, fond: 'surface.page', formes };
}

const DESSINS = [budgetCourses(), pourcentages(), climatMoyennes()];

// ===========================================================================
// L'ÉMETTEUR SVG — la source lisible.
// ===========================================================================
function versSvg(dessin) {
  const lignes = [
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${dessin.largeur} ${dessin.hauteur}" width="${dessin.largeur}" height="${dessin.hauteur}">`,
    `  <!-- Généré par scripts/illustrations-demo.mjs — ne pas éditer à la main. -->`,
    `  <rect x="0" y="0" width="${dessin.largeur}" height="${dessin.hauteur}" fill="${couleur(dessin.fond)}"/>`,
  ];
  for (const f of dessin.formes) {
    if (f.type === 'disque') {
      lignes.push(
        `  <circle cx="${arrondi(f.cx)}" cy="${arrondi(f.cy)}" r="${arrondi(f.r)}" fill="${couleur(f.couleur)}"/>`,
      );
    } else {
      lignes.push(
        `  <rect x="${arrondi(f.x)}" y="${arrondi(f.y)}" width="${arrondi(f.w)}" height="${arrondi(f.h)}" rx="${arrondi(f.rayon)}" fill="${couleur(f.couleur)}"/>`,
      );
    }
  }
  lignes.push('</svg>', '');
  return lignes.join('\n');
}

const arrondi = (n) => Number(n.toFixed(2));

// ===========================================================================
// LE RENDU MATRICIEL — le livrable.
//
// Suréchantillonnage 3×, puis moyenne par bloc : les bords sont lissés sans
// qu'aucune forme ait à connaître l'anticrénelage. Le fond est opaque, donc le
// PNG sort en type de couleur 2 (RVB sans alpha) et il n'y a rien à aplatir.
// ===========================================================================
function dansLeDisque(f, x, y) {
  const dx = x - f.cx;
  const dy = y - f.cy;
  return dx * dx + dy * dy <= f.r * f.r;
}

function dansLeRect(f, x, y) {
  if (x < f.x || x > f.x + f.w || y < f.y || y > f.y + f.h) return false;
  const r = Math.min(f.rayon, f.w / 2, f.h / 2);
  if (r <= 0) return true;
  // Hors des quatre coins, l'appartenance est immédiate.
  const cx = Math.min(Math.max(x, f.x + r), f.x + f.w - r);
  const cy = Math.min(Math.max(y, f.y + r), f.y + f.h - r);
  const dx = x - cx;
  const dy = y - cy;
  return dx * dx + dy * dy <= r * r;
}

function cadre(f) {
  return f.type === 'disque'
    ? [f.cx - f.r, f.cy - f.r, f.cx + f.r, f.cy + f.r]
    : [f.x, f.y, f.x + f.w, f.y + f.h];
}

function versPixels(dessin) {
  const L = dessin.largeur * SUR;
  const H = dessin.hauteur * SUR;
  const grand = Buffer.alloc(L * H * 3);
  const fond = octets(dessin.fond);
  for (let i = 0; i < grand.length; i += 3) {
    grand[i] = fond[0];
    grand[i + 1] = fond[1];
    grand[i + 2] = fond[2];
  }

  for (const f of dessin.formes) {
    const [x0, y0, x1, y1] = cadre(f);
    const encre = octets(f.couleur);
    const dedans = f.type === 'disque' ? dansLeDisque : dansLeRect;
    const debutY = Math.max(0, Math.floor(y0 * SUR));
    const finY = Math.min(H - 1, Math.ceil(y1 * SUR));
    const debutX = Math.max(0, Math.floor(x0 * SUR));
    const finX = Math.min(L - 1, Math.ceil(x1 * SUR));
    for (let py = debutY; py <= finY; py += 1) {
      const y = (py + 0.5) / SUR;
      for (let px = debutX; px <= finX; px += 1) {
        const x = (px + 0.5) / SUR;
        if (!dedans(f, x, y)) continue;
        const o = (py * L + px) * 3;
        grand[o] = encre[0];
        grand[o + 1] = encre[1];
        grand[o + 2] = encre[2];
      }
    }
  }

  // La moyenne par bloc de SUR × SUR.
  const petit = Buffer.alloc(dessin.largeur * dessin.hauteur * 3);
  const parBloc = SUR * SUR;
  for (let y = 0; y < dessin.hauteur; y += 1) {
    for (let x = 0; x < dessin.largeur; x += 1) {
      let r = 0;
      let v = 0;
      let b = 0;
      for (let dy = 0; dy < SUR; dy += 1) {
        const ligne = (y * SUR + dy) * L;
        for (let dx = 0; dx < SUR; dx += 1) {
          const o = (ligne + x * SUR + dx) * 3;
          r += grand[o];
          v += grand[o + 1];
          b += grand[o + 2];
        }
      }
      const o = (y * dessin.largeur + x) * 3;
      petit[o] = Math.round(r / parBloc);
      petit[o + 1] = Math.round(v / parBloc);
      petit[o + 2] = Math.round(b / parBloc);
    }
  }
  return petit;
}

// --------------------------------------------------------------- encodage PNG
const SIGNATURE = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

const CRC = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n += 1) {
    let c = n;
    for (let k = 0; k < 8; k += 1) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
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

function versPng(dessin, pixels) {
  const ligne = dessin.largeur * 3;
  const brut = Buffer.alloc(dessin.hauteur * (ligne + 1));
  for (let y = 0; y < dessin.hauteur; y += 1) {
    // Filtre « sub » : chaque octet moins celui du pixel précédent. Sur des
    // aplats, la différence est nulle presque partout, ce qui compresse mieux
    // que le filtre « aucun » — et une image de contenu doit être légère pour
    // une famille en zone mal couverte.
    const depart = y * (ligne + 1);
    brut[depart] = 1;
    for (let x = 0; x < ligne; x += 1) {
      const precedent = x >= 3 ? pixels[y * ligne + x - 3] : 0;
      brut[depart + 1 + x] = (pixels[y * ligne + x] - precedent) & 0xff;
    }
  }
  const entete = Buffer.alloc(13);
  entete.writeUInt32BE(dessin.largeur, 0);
  entete.writeUInt32BE(dessin.hauteur, 4);
  entete[8] = 8; // huit bits par canal
  entete[9] = 2; // RVB, sans alpha
  return Buffer.concat([
    SIGNATURE,
    morceau('IHDR', entete),
    morceau('IDAT', deflateSync(brut, { level: 9 })),
    morceau('IEND', Buffer.alloc(0)),
  ]);
}

// ===========================================================================
// LA MARCHE.
// ===========================================================================
const verification = process.argv.includes('--check');
mkdirSync(SOURCES_SVG, { recursive: true });
mkdirSync(LIVRABLES_PNG, { recursive: true });

let derive = 0;
for (const dessin of DESSINS) {
  const svg = versSvg(dessin);
  const cheminSvg = path.join(SOURCES_SVG, `${dessin.nom}.svg`);

  if (verification) {
    // La DÉRIVE DES TOKENS, et c'est tout l'intérêt du mode `--check` : si
    // quelqu'un change `lilas` dans `tokens.json` sans régénérer, le SVG
    // versionné ne correspond plus aux tokens, donc le PNG déposé dans le seau
    // non plus. Le PNG n'est pas comparé octet par octet : `deflateSync` ne
    // promet pas le même flux d'une version de Node à l'autre, et une barrière
    // qui échoue au changement d'outil n'apprend rien. Le SVG porte les mêmes
    // couleurs et la même géométrie : c'est lui qui tient la preuve.
    let existant = null;
    try {
      existant = readFileSync(cheminSvg, 'utf8');
    } catch {
      existant = null;
    }
    if (existant !== svg) {
      derive += 1;
      console.error(`  ✗ ${path.relative(RACINE, cheminSvg)} ne correspond plus aux tokens.`);
    }
    continue;
  }

  writeFileSync(cheminSvg, svg);
  const png = versPng(dessin, versPixels(dessin));
  if (png.length > 2 * 1024 * 1024) {
    throw new Error(
      `${dessin.nom}.png pèse ${png.length} octets : le seau « media » refuse au-delà de deux mébioctets.`,
    );
  }
  const cheminPng = path.join(LIVRABLES_PNG, `${dessin.nom}.png`);
  writeFileSync(cheminPng, png);
  console.log(
    `  ${dessin.nom}  ${dessin.largeur}×${dessin.hauteur}  ${png.length} octets  ` +
      `(${path.relative(RACINE, cheminPng)})`,
  );
}

if (verification) {
  if (derive > 0) {
    console.error(
      `\n${derive} illustration(s) de démonstration en dérive. Relancer : ` +
        `node scripts/illustrations-demo.mjs`,
    );
    process.exit(1);
  }
  console.log('Illustrations de démonstration : conformes aux tokens.');
}
