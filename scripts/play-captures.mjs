#!/usr/bin/env node
/**
 * LES CAPTURES DE L'ÉMULATEUR, RENDUES ACCEPTABLES PAR GOOGLE.
 *
 * Une seule chose à faire, et elle est invisible : **retirer le canal alpha**.
 *
 * POURQUOI ELLE EXISTE. `adb exec-out screencap -p` rend du PNG **RGBA**, donc
 * 32 bits — c'est le format de toutes les captures du dépôt, vérifié sur
 * `docs/screens/android/a6/`. Et Google exige, pour une capture de fiche,
 * « JPEG or 24-bit PNG (no alpha) » (page d'aide 9866151, consultée le
 * 2026-12-22). Les images sont donc justes à l'œil et refusées au téléversement,
 * ce qui est exactement le genre de mur qu'on rencontre le soir du dépôt.
 *
 * CE QU'ELLE NE FAIT PAS. Elle ne recadre pas, ne redimensionne pas, n'ajoute
 * ni cadre ni légende, ne change pas un pixel de couleur. Une capture de fiche
 * doit montrer l'application telle qu'elle est — c'est aussi ce que Google
 * recommande (« use captured footage »). Le seul octet qui disparaît est un
 * alpha qui valait 255 partout : `sansCanalAlpha` REFUSE de travailler sur une
 * image réellement translucide plutôt que de l'aplatir sur un fond choisi
 * toute seule.
 *
 * Usage, après avoir déposé l'artefact du workflow dans le dossier :
 *
 *     node scripts/play-captures.mjs
 *
 * Puis `node scripts/check-play-vitrine.mjs` dit si le résultat passe.
 */
import { readFileSync, writeFileSync, existsSync, readdirSync } from 'node:fs';
import path from 'node:path';
import { sansCanalAlpha, typeDeCouleur } from '../packages/brand/scripts/png.mjs';

const DOSSIER = 'docs/screens/android/a7-store';

if (!existsSync(DOSSIER)) {
  console.error(
    `« ${DOSSIER} » n'existe pas.\n` +
      'Les captures viennent du workflow « Captures Android », lot « a7-store » :\n' +
      'télécharge son artefact et décompresse-le ici. Voir docs/android/depot-play.md § 5.',
  );
  process.exit(1);
}

const images = readdirSync(DOSSIER)
  .filter((n) => n.toLowerCase().endsWith('.png'))
  .sort();

if (images.length === 0) {
  console.error(`« ${DOSSIER} » est vide : il n'y a rien à convertir.`);
  process.exit(1);
}

let convertis = 0;
let deja = 0;

for (const nom of images) {
  const chemin = path.join(DOSSIER, nom);
  const avant = readFileSync(chemin);
  if (typeDeCouleur(avant) === 2) {
    deja += 1;
    continue;
  }
  const apres = sansCanalAlpha(avant);
  writeFileSync(chemin, apres);
  convertis += 1;
  console.log(
    `  ${nom} : ${(avant.length / 1024).toFixed(0)} Ko → ${(apres.length / 1024).toFixed(0)} Ko, sans alpha.`,
  );
}

// UNE MESURE, PAS UNE INTENTION : on relit ce qu'on vient d'écrire.
const restants = images.filter((n) => typeDeCouleur(readFileSync(path.join(DOSSIER, n))) !== 2);
if (restants.length) {
  console.error(`\nCes fichiers portent encore un canal alpha : ${restants.join(', ')}`);
  process.exit(1);
}

console.log(
  `\n${convertis} capture(s) converties, ${deja} déjà sans alpha. ` +
    `${images.length} au total dans ${DOSSIER}.`,
);
