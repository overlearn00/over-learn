/**
 * LA GÉOMÉTRIE DU LOGO « LA BULLE QUI PARLE » — des nombres, aucune couleur.
 *
 * Ce fichier est la SOURCE du dessin. Il ne connaît pas les tokens : il rend
 * des chemins SVG, et c'est `scripts/build.mjs` qui pose les couleurs dessus en
 * les lisant dans `packages/design-tokens/tokens.json`. La séparation n'est pas
 * décorative — elle est ce qui permet à la barrière `check-logo-tokens.mjs` de
 * dire « cette couleur ne correspond plus au token » au lieu de « ce fichier a
 * changé ».
 *
 * D'OÙ VIENNENT LES NOMBRES. De la planche des trois pistes présentée à
 * Ibrahima et Aïda, mesurée au pixel (la bulle de la piste C y fait 102 px de
 * large). Le repère maître ramène cette largeur à 1000 : chaque proportion
 * ci-dessous est donc la proportion relevée, pas une proportion inventée.
 * Le détail de la mesure est dans `docs/design/logo.md`.
 *
 * LE REPÈRE. `0 0 1000 1010`, y vers le bas. Le corps de la bulle occupe
 * 1000 × 820 ; la pointe descend jusqu'à 1010. Aucune marge : chaque
 * déclinaison pose la sienne, parce qu'une marge utile pour une favicon est
 * une marge fausse pour une icône adaptative Android.
 */

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ICI = dirname(fileURLToPath(import.meta.url));

/** Les contours de Fraunces, extraits une fois (voir scripts/extraire-contours-fraunces.py). */
export const contours = JSON.parse(readFileSync(join(ICI, 'contours-ol.json'), 'utf8'));

/* --------------------------------------------------------------------------
   LES PROPORTIONS RELEVÉES SUR LA PLANCHE
   -------------------------------------------------------------------------- */

export const REPERE = { largeur: 1000, hauteur: 1010 };

/** Le corps de la bulle : un rectangle à grands angles arrondis. */
const CORPS = { largeur: 1000, hauteur: 820, rayon: 216 };

/**
 * LA POINTE, EN BAS À GAUCHE. Sa position est ce qui fait qu'une bulle est une
 * bulle et non une pastille : relevée sur la planche, sa base court de x = 240
 * à x = 450 et son sommet tombe à (196, 1010). Elle déborde donc à GAUCHE de sa
 * propre base — c'est ce débord qui lui donne l'air d'une parole et non d'un
 * triangle collé.
 */
const POINTE = { baseGauche: 240, baseDroite: 450, sommetX: 196, sommetY: 1010 };

/**
 * LE SOURIRE : un ARC DE CERCLE, pas une courbe de Bézier.
 *
 * Ce n'est pas un détail d'implémentation. Le contour d'un arc de cercle épaissi
 * est, exactement, deux arcs concentriques et deux demi-cercles — quatre
 * commandes `A`, sans aucune approximation. Le contour d'une Bézier épaissie
 * s'approche par échantillonnage. Comme la variante monochrome DÉCOUPE le
 * sourire dans la bulle (règle de remplissage `evenodd`), il faut ce contour
 * exact, et il faut qu'il soit le même que celui des variantes en couleur.
 * Un seul `d` pour les deux : aucun risque que les deux dessins divergent.
 *
 * Les trois points relevés sur la planche (extrémités à y = 635, creux à
 * y = 669, corde de 230) donnent un cercle de centre (500 ; 457,5) et de rayon
 * 211,5. La flèche fait 34 — c'est elle, et non la corde, qui décide si le
 * sourire se lit : plus plate, la bouche devient une barre.
 */
const SOURIRE = { centreX: 500, centreY: 457.5, rayon: 211.5, demiAngleCos: 115 / 211.5 };

/** La hauteur de capitale du « OL », et la ligne de base, relevées sur la planche. */
const LETTRES = { hauteurCapitale: 284, ligneDeBase: 529 };

/**
 * L'ÉPAISSEUR DU SOURIRE, et la seule chose que l'on CHANGE entre les coupes.
 *
 * - `affiche` : 34, la valeur relevée sur la planche. C'est le logo.
 * - `icone` : 50, et le bloc « OL + sourire » agrandi de 12 %.
 *
 * POURQUOI DEUX COUPES, ET C'EST LE PIÈGE NOMMÉ DANS LE BRIEF : une icône
 * d'application n'est pas le logo réduit. À 60 px, un trait de 34/1000 fait
 * deux pixels, et deux pixels d'anticrénelage sur du corail, c'est une tache
 * grise. La coupe `icone` épaissit le sourire et grossit les lettres pour que
 * la bulle garde une BOUCHE à la taille où on la regarde vraiment. Rien d'autre
 * ne change : même bulle, même pointe, même lettres.
 */
export const COUPES = {
  affiche: { trait: 34, echelleContenu: 1 },
  icone: { trait: 50, echelleContenu: 1.12 },
};

/* --------------------------------------------------------------------------
   LES CHEMINS
   -------------------------------------------------------------------------- */

const n = (v) => {
  const arrondi = Math.round(v * 100) / 100;
  return Object.is(arrondi, -0) ? '0' : String(arrondi);
};

/**
 * LA SILHOUETTE DE LA BULLE — corps et pointe en UN SEUL contour fermé.
 *
 * Deux chemins superposés donneraient, sur un fond translucide ou en découpe,
 * une couture visible à la jonction. Un contour unique n'en a pas.
 */
export function cheminBulle() {
  const { largeur: L, hauteur: H, rayon: r } = CORPS;
  const { baseGauche, baseDroite, sommetX, sommetY } = POINTE;
  return [
    `M ${n(r)} 0`,
    `H ${n(L - r)}`,
    `A ${n(r)} ${n(r)} 0 0 1 ${n(L)} ${n(r)}`,
    `V ${n(H - r)}`,
    `A ${n(r)} ${n(r)} 0 0 1 ${n(L - r)} ${n(H)}`,
    `H ${n(baseDroite)}`,
    `L ${n(sommetX)} ${n(sommetY)}`,
    `L ${n(baseGauche)} ${n(H)}`,
    `H ${n(r)}`,
    `A ${n(r)} ${n(r)} 0 0 1 0 ${n(H - r)}`,
    `V ${n(r)}`,
    `A ${n(r)} ${n(r)} 0 0 1 ${n(r)} 0`,
    'Z',
  ].join(' ');
}

/**
 * LE CONTOUR DU SOURIRE, épaissi de `trait` et terminé par deux demi-cercles.
 *
 * Quatre arcs, aucune approximation : arc extérieur (rayon + demi-trait),
 * bouchon droit, arc intérieur (rayon − demi-trait), bouchon gauche.
 */
export function cheminSourire(trait) {
  const { centreX: cx, centreY: cy, rayon: R, demiAngleCos } = SOURIRE;
  const h = trait / 2;
  const sin = demiAngleCos;
  const cos = Math.sqrt(1 - sin * sin);
  // Les deux directions (unitaires) qui partent du centre vers les extrémités.
  const pt = (rayon, signe) => [cx + signe * sin * rayon, cy + cos * rayon];
  const [exGx, exGy] = pt(R + h, -1);
  const [exDx, exDy] = pt(R + h, +1);
  const [inDx, inDy] = pt(R - h, +1);
  const [inGx, inGy] = pt(R - h, -1);
  return [
    `M ${n(exGx)} ${n(exGy)}`,
    `A ${n(R + h)} ${n(R + h)} 0 0 0 ${n(exDx)} ${n(exDy)}`,
    `A ${n(h)} ${n(h)} 0 0 0 ${n(inDx)} ${n(inDy)}`,
    `A ${n(R - h)} ${n(R - h)} 0 0 1 ${n(inGx)} ${n(inGy)}`,
    `A ${n(h)} ${n(h)} 0 0 0 ${n(exGx)} ${n(exGy)}`,
    'Z',
  ].join(' ');
}

/**
 * LA TRANSFORMATION QUI POSE UNE LETTRE DE FRAUNCES DANS LE REPÈRE DU LOGO.
 *
 * Les contours sortent de la police en unités d'em (2000), ligne de base à
 * y = 0. Il faut les mettre à l'échelle de la hauteur de capitale relevée
 * (284) et les porter sur la ligne de base du logo (529). Le « OL » est centré
 * horizontalement sur l'axe de la bulle : avec les chasses de Fraunces il
 * laisse 216 de marge de chaque côté — exactement le rayon des angles, ce qui
 * n'est pas voulu mais tombe juste, et donne les lettres à l'aplomb des côtés
 * droits de la bulle.
 */
export function lettres() {
  const k = LETTRES.hauteurCapitale / contours.police.hauteurCapitale;
  const O = contours.lettres.O;
  const L = contours.lettres.L;
  const largeurVisible = (O.chasse + L.bornes.x1 - O.bornes.x0) * k;
  const depart = (REPERE.largeur - largeurVisible) / 2 - O.bornes.x0 * k;
  return [
    { lettre: 'O', d: O.d, x: depart, y: LETTRES.ligneDeBase, k },
    { lettre: 'L', d: L.d, x: depart + O.chasse * k, y: LETTRES.ligneDeBase, k },
  ];
}

/**
 * LE CENTRE OPTIQUE DU BLOC « OL + sourire », autour duquel la coupe `icone`
 * l'agrandit. Le haut du « O » déborde la hauteur de capitale (c'est la
 * surlongueur d'une lettre ronde, et elle est voulue) ; le bas est celui du
 * sourire.
 */
export function centreContenu() {
  const k = LETTRES.hauteurCapitale / contours.police.hauteurCapitale;
  const haut = LETTRES.ligneDeBase + contours.lettres.O.bornes.haut * k;
  const bas = SOURIRE.centreY + SOURIRE.rayon + COUPES.affiche.trait / 2;
  return { x: REPERE.largeur / 2, y: (haut + bas) / 2 };
}

/** Un chemin SVG translaté puis mis à l'échelle, sans passer par `transform`. */
export function transformation({ x = 0, y = 0, k = 1 }) {
  return `translate(${n(x)} ${n(y)}) scale(${n(k)})`;
}

/** Tous les chemins d'une coupe, dans l'ordre du dessin. */
export function marque(coupe = 'affiche') {
  const { trait, echelleContenu } = COUPES[coupe];
  const c = centreContenu();
  return {
    bulle: cheminBulle(),
    contenu: {
      transformation:
        echelleContenu === 1
          ? null
          : `translate(${n(c.x)} ${n(c.y)}) scale(${n(echelleContenu)}) translate(${n(-c.x)} ${n(-c.y)})`,
      sourire: cheminSourire(trait),
      lettres: lettres(),
    },
  };
}

export { CORPS, POINTE, SOURIRE, LETTRES, n };
