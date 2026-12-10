#!/usr/bin/env node
/**
 * BARRIÈRE « LOGO = TOKENS » — un fichier de marque qui s'écarte de la palette
 * fait ÉCHOUER la construction.
 *
 * POURQUOI ELLE EXISTE. Le logo vit en onze fichiers : un SVG maître, deux
 * variantes de thème, une monochrome, deux tuiles d'icône, cinq fichiers
 * Android, une favicon. Chacun porte les mêmes deux couleurs. Le jour où Aïda
 * ajuste le corail dans `tokens.json`, onze fichiers deviennent faux EN
 * SILENCE : rien ne plante, aucun test ne tombe, et l'icône de l'application
 * garde l'ancien corail pendant des mois — jusqu'à ce que quelqu'un pose la
 * capture d'écran à côté du site.
 *
 * Un commentaire « ne pas éditer à la main » n'empêche rien. Cette barrière,
 * si : elle RECALCULE les onze fichiers depuis `packages/brand/geometrie.mjs`
 * et `packages/design-tokens/tokens.json`, et compare au disque.
 *
 * ELLE PEUT ÉCHOUER, ET C'EST TOUT SON INTÉRÊT (ADR 0078 : une commande qui
 * attend ne mesure pas). Pour la voir rouge :
 *
 *     # change le corail dans packages/design-tokens/tokens.json
 *     node scripts/check-logo-tokens.mjs   # -> code de sortie 1, la ligne fautive est nommée
 *     node packages/brand/scripts/build.mjs && node packages/brand/scripts/rendus.mjs
 *     node scripts/check-logo-tokens.mjs   # -> vert
 *
 * CE QU'ELLE NE VOIT PAS, et c'est écrit plutôt que caché : les PNG. Ils
 * demandent Chromium, que la CI n'a pas forcément, et les recalculer ici
 * coûterait une minute à chaque exécution. Un PNG périmé reste donc possible —
 * c'est `rendus.mjs` qu'il faut relancer après `build.mjs`, et la liste des PNG
 * concernés est imprimée ci-dessous à chaque passage pour qu'on ne l'oublie pas.
 *
 * Usage : node scripts/check-logo-tokens.mjs
 */
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fichiersDuLogo } from '../packages/brand/scripts/build.mjs';
import { TOKENS_DU_LOGO, tokensParValeur } from '../packages/brand/couleurs.mjs';

const RACINE = process.cwd();
const erreurs = [];

/** Toutes les valeurs que le logo a le droit de porter, et le token qui les donne. */
const autorisees = new Map();
for (const mode of ['light', 'dark']) {
  for (const [valeur, token] of tokensParValeur(mode)) {
    autorisees.set(valeur, `${token} (${mode})`);
  }
}

/** Les couleurs écrites dans un fichier de marque, quelle que soit sa syntaxe. */
function couleursDe(contenu) {
  return [
    ...contenu.matchAll(/(?:fill|stroke|android:fillColor)="(#[0-9a-fA-F]{3,8}|currentColor)"/g),
  ].map((m) => m[1]);
}

const PNG_DEPENDANTS = [
  'packages/brand/generated/ios/AppIcon-1024.png',
  'apps/web/public/apple-touch-icon.png',
  'apps/web/public/icon-192.png',
  'apps/web/public/icon-512.png',
  'apps/web/public/favicon.ico',
  'docs/design/preuves/planche-controle.png',
  'docs/design/preuves/android-masques.png',
];

const attendus = fichiersDuLogo();
let compteCouleurs = 0;

for (const [chemin, attendu] of attendus) {
  const relatif = path.relative(RACINE, chemin);

  // 1. CHAQUE COULEUR VIENT-ELLE D'UN TOKEN ? C'est le contrôle qui NOMME le
  //    coupable : « ce fichier porte #E8735A, aucun token ne vaut cela ».
  for (const couleur of couleursDe(attendu)) {
    compteCouleurs += 1;
    if (couleur === 'currentColor') {
      if (!relatif.endsWith('logo-mono.svg')) {
        erreurs.push(`${relatif} : « currentColor » n'est admis que dans la variante monochrome.`);
      }
      continue;
    }
    if (!autorisees.has(couleur.toUpperCase())) {
      erreurs.push(
        `${relatif} : la couleur ${couleur} ne correspond à AUCUN token du logo ` +
          `(${TOKENS_DU_LOGO.join(', ')}). Une couleur de logo ne s'invente pas : ` +
          `elle se décide avec Aïda, s'ajoute dans packages/design-tokens/tokens.json, ` +
          `puis se régénère.`,
      );
    }
  }

  // 2. LE FICHIER SUR LE DISQUE EST-IL CELUI QUE LES TOKENS DONNENT ?
  let surDisque;
  try {
    surDisque = readFileSync(chemin, 'utf8');
  } catch {
    erreurs.push(`${relatif} : fichier absent — lancer « node packages/brand/scripts/build.mjs ».`);
    continue;
  }
  if (surDisque !== attendu) {
    const ligneFautive = attendu
      .split('\n')
      .findIndex((ligne, i) => ligne !== surDisque.split('\n')[i]);
    erreurs.push(
      `${relatif} : le fichier ne correspond plus à la géométrie et aux tokens ` +
        `(premier écart ligne ${ligneFautive + 1}). Les couleurs ou le dessin ont changé ` +
        `d'un côté seulement : lancer « node packages/brand/scripts/build.mjs », puis ` +
        `« node packages/brand/scripts/rendus.mjs » pour les images matricielles.`,
    );
  }
}

if (erreurs.length) {
  console.error('[logo-tokens] le logo ne correspond plus à la palette :');
  for (const e of erreurs) console.error(`  - ${e}`);
  console.error(
    `\n  Et ne pas oublier les images matricielles, qu'aucune barrière ne vérifie :\n` +
      PNG_DEPENDANTS.map((p) => `    ${p}`).join('\n'),
  );
  process.exit(1);
}

console.log(
  `[logo-tokens] ${attendus.length} fichiers de marque, ${compteCouleurs} couleurs, ` +
    `toutes issues de ${TOKENS_DU_LOGO.join(' / ')}.`,
);
