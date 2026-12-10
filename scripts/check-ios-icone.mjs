#!/usr/bin/env node
/**
 * BARRIÈRE : l'icône de l'application iOS est-elle posée, et est-elle encore
 * celle de la charte ?
 *
 * L'icône vit à deux endroits, et pour la même raison qu'Android :
 *
 *   - `packages/brand/generated/ios/AppIcon-1024.png` — la source, rendue par
 *     `packages/brand/scripts/rendus.mjs` depuis la charte v2 d'Aïda ;
 *   - `apps/ios/Overlearn/Assets.xcassets/AppIcon.appiconset/` — la copie,
 *     parce qu'`actool` ne lit que les fichiers posés DANS le jeu d'icônes.
 *
 * POURQUOI CETTE BARRIÈRE EXISTE. Le lot du logo a rendu ce PNG sans que rien
 * ne le branche : le catalogue n'avait pas de `AppIcon.appiconset` et
 * `ASSETCATALOG_COMPILER_APPICON_NAME` était vide, donc l'application se
 * serait installée avec un carré blanc — et personne ne l'aurait vu avant
 * l'App Store, parce qu'aucun test ne regarde une icône. Android avait
 * exactement le même trou (`check-android-icone.mjs`). Deux plateformes, deux
 * barrières.
 *
 * CE QU'ELLE VÉRIFIE QU'UN ŒIL NE VÉRIFIE PAS :
 *
 *   1. la copie est identique à la source, à l'octet près ;
 *   2. le PNG fait 1024 × 1024 et n'a PAS de canal alpha — Apple refuse une
 *      icône transparente à l'envoi, après les dix minutes de téléversement ;
 *   3. le `Contents.json` nomme ce fichier, en une seule entrée `universal` ;
 *   4. `project.yml` ET le `project.pbxproj` engendré portent le nom du jeu.
 *      Le quatrième point attrape le cas le plus sournois : un `project.yml`
 *      corrigé sans `pnpm ios:project`, donc un projet Xcode qui ignore
 *      l'icône alors que le dépôt a l'air juste.
 */
import { readFileSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { typeDeCouleur } from '../packages/brand/scripts/png.mjs';

const SOURCE = 'packages/brand/generated/ios/AppIcon-1024.png';
const JEU = 'apps/ios/Overlearn/Assets.xcassets/AppIcon.appiconset';
const FICHIER = 'AppIcon-1024.png';
const PROJECT_YML = 'apps/ios/project.yml';
const PBXPROJ = 'apps/ios/Overlearn.xcodeproj/project.pbxproj';
const NOM_DU_JEU = 'AppIcon';
const COTE = 1024;

const empreinte = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
const fautes = [];

// 1. La source et la copie, à l'octet près.
const copie = `${JEU}/${FICHIER}`;
let png = null;
if (!existsSync(SOURCE)) {
  fautes.push(
    `${SOURCE} manque : le paquet brand ne rend plus l'icône iOS (\`pnpm --filter @over-learn/brand run rendus\`).`,
  );
} else if (!existsSync(copie)) {
  fautes.push(
    `${copie} manque. Recopie-le depuis ${SOURCE} : actool ne lit que dans le jeu d'icônes.`,
  );
} else {
  const a = empreinte(SOURCE);
  const b = empreinte(copie);
  if (a !== b) {
    fautes.push(
      `${copie} a dérivé de ${SOURCE}.\n` +
        `    source ${a.slice(0, 12)}  copie ${b.slice(0, 12)}\n` +
        `    Recopie la source : l'app ne décide pas de la charte.`,
    );
  }
  png = readFileSync(copie);
}

// 2. Ce qu'Apple exige du fichier lui-même, lu dans l'en-tête et non supposé.
if (png) {
  if (png.length < 33 || png.readUInt32BE(0) !== 0x89504e47) {
    fautes.push(`${copie} n'est pas un PNG.`);
  } else {
    const largeur = png.readUInt32BE(16);
    const hauteur = png.readUInt32BE(20);
    if (largeur !== COTE || hauteur !== COTE) {
      fautes.push(
        `${copie} fait ${largeur} × ${hauteur} au lieu de ${COTE} × ${COTE}. ` +
          `Apple refuse toute autre taille pour l'icône de la fiche.`,
      );
    }
    const type = typeDeCouleur(png);
    if (type !== 2 && type !== 0) {
      fautes.push(
        `${copie} a un canal alpha (type de couleur ${type}). App Store Connect ` +
          `rejette une icône transparente APRÈS le téléversement : le PNG doit être opaque.`,
      );
    }
  }
}

// 3. Le descripteur du jeu.
const contents = `${JEU}/Contents.json`;
if (!existsSync(contents)) {
  fautes.push(`${contents} manque : sans lui, le dossier n'est pas un jeu d'icônes pour actool.`);
} else {
  let json = null;
  try {
    json = JSON.parse(readFileSync(contents, 'utf8'));
  } catch (e) {
    fautes.push(`${contents} n'est pas du JSON valide : ${e.message}`);
  }
  if (json) {
    const images = Array.isArray(json.images) ? json.images : [];
    const entree = images.find((i) => i.filename === FICHIER);
    if (!entree) {
      fautes.push(`${contents} ne nomme pas « ${FICHIER} » : actool compilerait un jeu vide.`);
    } else if (entree.idiom !== 'universal' || entree.size !== `${COTE}x${COTE}`) {
      fautes.push(
        `${contents} décrit « ${FICHIER} » en idiome « ${entree.idiom} » / taille ` +
          `« ${entree.size} » ; attendu « universal » / « ${COTE}x${COTE} » ` +
          `(le format d'icône unique, depuis Xcode 14).`,
      );
    }
  }
}

// 4. Les deux réglages : celui qu'on écrit, et celui qui est engendré.
for (const [chemin, motif, remede] of [
  [
    PROJECT_YML,
    new RegExp(`ASSETCATALOG_COMPILER_APPICON_NAME:\\s*${NOM_DU_JEU}\\s*$`, 'm'),
    `Mets \`ASSETCATALOG_COMPILER_APPICON_NAME: ${NOM_DU_JEU}\` : sans lui le catalogue contient le dessin et l'app s'installe avec un carré blanc.`,
  ],
  [
    PBXPROJ,
    new RegExp(`ASSETCATALOG_COMPILER_APPICON_NAME\\s*=\\s*${NOM_DU_JEU}\\s*;`),
    `Relance \`pnpm ios:project\` : le projet Xcode est engendré depuis ${PROJECT_YML} et ne doit jamais être corrigé à la main.`,
  ],
]) {
  if (!existsSync(chemin)) {
    fautes.push(`${chemin} manque.`);
    continue;
  }
  if (!motif.test(readFileSync(chemin, 'utf8'))) {
    fautes.push(`${chemin} ne porte pas le nom du jeu « ${NOM_DU_JEU} ».\n    ${remede}`);
  }
}

if (fautes.length > 0) {
  console.error("L'icône de l'application iOS n'est pas branchée sur la charte :\n");
  for (const f of fautes) console.error(`  - ${f}`);
  console.error(
    `\nLa source est \`${SOURCE}\`, rendue depuis la charte.\n` +
      'Ne corrige jamais la copie à la main pour faire taire cette barrière.',
  );
  process.exit(1);
}

console.log(
  `Icône iOS : ${COTE} × ${COTE} opaque, identique à la charte, décrite par le jeu ` +
    `« ${NOM_DU_JEU} » et nommée dans project.yml comme dans le projet engendré.`,
);
