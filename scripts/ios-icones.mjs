#!/usr/bin/env node
/**
 * LES ICÔNES DE L'APPLICATION, EN PDF VECTORIEL — le format décidé par
 * l'[ADR 0051](../docs/adr/0051-format-des-pieces-d-avatar-pour-le-natif.md).
 *
 * Elles viennent de **lucide-react**, le même jeu que le web, pour que le même
 * nom donne le même pictogramme sur les deux plateformes. Le fichier
 * `apps/web/components/icon.tsx` est le registre de référence ; celui-ci en
 * reprend les entrées dont l'application famille a besoin.
 *
 * POURQUOI UN PDF ET NON UN PNG : une icône monochrome sur une seule couche est
 * le cas d'usage exact de l'image de gabarit (`Template Image`) d'un catalogue
 * d'assets — un fichier, toutes les échelles, et la couleur posée à
 * l'exécution par un token. Un PNG demanderait trois densités par icône et ne
 * suivrait pas le mode sombre.
 *
 * POURQUOI CHROMIUM : il est déjà sur la machine (Playwright, pour les tests du
 * web) et il sait imprimer une page en PDF vectoriel. Aucune dépendance nouvelle,
 * aucun analyseur de chemins SVG à écrire, et surtout : la géométrie n'est pas
 * recopiée. Elle est lue dans le paquet lucide installé, donc elle ne peut pas
 * diverger de celle du web.
 *
 * LA VÉRIFICATION COMPTE AUTANT QUE LA FABRICATION. Un navigateur qui rastérise
 * rendrait un PDF qui a l'air juste et qui est flou sur un grand écran : le
 * script refuse donc un fichier qui contient une image matricielle, et dit la
 * taille de chacun.
 *
 * La licence ISC de lucide est recopiée à côté des quatre licences de polices :
 * elle voyage avec les fichiers, c'est sa seule condition.
 *
 * Usage : node scripts/ios-icones.mjs
 */
import {
  mkdirSync,
  readFileSync,
  writeFileSync,
  copyFileSync,
  readdirSync,
  existsSync,
} from 'node:fs';
import path from 'node:path';
import { inflateSync } from 'node:zlib';
import { chromium } from 'playwright';

const racine = path.resolve(import.meta.dirname, '..');
const CATALOGUE = path.join(racine, 'apps/ios/Overlearn/Assets.xcassets');
const LICENCES = path.join(racine, 'apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/Licences');

/**
 * LES ICÔNES DONT LES ÉCRANS DE LA FAMILLE ONT BESOIN, et leur nom lucide.
 *
 * La clé est le nom employé par le code iOS, et c'est CELUI DU REGISTRE WEB :
 * « une icône par idée », la règle de `icon.tsx`. Ajouter une entrée ici est la
 * seule façon d'embarquer une icône — un import libre finirait par donner trois
 * pictogrammes au même concept.
 */
const ICONES = {
  children: 'users',
  billing: 'credit-card',
  settings: 'settings',
  signOut: 'log-out',
  notifications: 'bell',
  // La barre d'onglets de l'enfant : les quatre dessins de `child-shell.tsx`.
  home: 'house',
  exercises: 'list-checks',
  courses: 'book-open',
  progress: 'trending-up',
  // LES ICÔNES DE BADGE (I5). Celles-là ne sont pas choisies par le code : la
  // colonne `badges.icon_name` est une DONNÉE qu'Aïda remplit depuis
  // l'administration, et le nom qu'elle choisit est un nom lucide. Les six
  // d'ici sont celles des badges publiés, et `award` est le repli du registre
  // web pour un nom qui n'a pas encore de dessin — un badge s'affiche toujours
  // avec une image, c'est tout l'objet d'un badge.
  //
  // Le nom iOS est ICI le nom lucide lui-même, et non un nom d'idée comme
  // `children` : c'est `icon_name` qui arrive de la base, et une seconde table
  // de correspondance serait une chose de plus à tenir à jour (ADR 0051).
  sprout: 'sprout',
  target: 'target',
  compass: 'compass',
  flame: 'flame',
  book: 'book',
  medal: 'medal',
  award: 'award',
  // LE MENU DE L'ADMINISTRATION (ADR 0092), aux noms du registre web. Les
  // entrées qui partagent un dessin avec la famille n'en ont pas un second :
  // `families` est `home`, `team` est `children`, `plans` est `billing`,
  // `lessons` est `courses`, `badges` est `award`.
  dashboard: 'layout-dashboard',
  texts: 'file-text',
  media: 'image',
  import: 'upload',
  site: 'layout-template',
  help: 'circle-question-mark',
  subjects: 'shapes',
  levels: 'graduation-cap',
  themes: 'tags',
  strings: 'languages',
  avatar: 'face-slightly-smiling', // « Smile » du registre web, renommé par lucide
  journal: 'scroll-text',
  simulation: 'flask-conical',
  legal: 'scale',
  security: 'shield-check',
};

/** Le paquet lucide installé, quelle que soit sa version résolue par pnpm. */
function dossierLucide() {
  const pnpm = path.join(racine, 'node_modules/.pnpm');
  const entree = readdirSync(pnpm).find((nom) => nom.startsWith('lucide-react@'));
  if (!entree) throw new Error('lucide-react introuvable dans node_modules/.pnpm');
  return path.join(pnpm, entree, 'node_modules/lucide-react');
}

const lucide = dossierLucide();

/** Le SVG d'une icône, construit depuis la géométrie du paquet lucide. */
async function svg(nomLucide) {
  const module = await import(path.join(lucide, 'dist/esm/icons', `${nomLucide}.mjs`));
  const noeuds = module.__iconData.node;
  const corps = noeuds
    .map(([balise, attributs]) => {
      const ecrits = Object.entries(attributs)
        .filter(([cle]) => cle !== 'key')
        .map(([cle, valeur]) => `${cle}="${valeur}"`)
        .join(' ');
      return `<${balise} ${ecrits} />`;
    })
    .join('');

  // Les réglages de trait sont ceux de lucide. `currentColor` ne sert pas ici
  // (le PDF portera du noir), mais la teinte réelle vient du token à
  // l'exécution : l'image est marquée « gabarit » dans le catalogue.
  return (
    `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" ` +
    `fill="none" stroke="black" stroke-width="2" stroke-linecap="round" ` +
    `stroke-linejoin="round">${corps}</svg>`
  );
}

/** Le `Contents.json` d'un jeu d'images à un seul PDF vectoriel. */
function contenu(fichier) {
  return (
    JSON.stringify(
      {
        images: [{ filename: fichier, idiom: 'universal' }],
        info: { author: 'xcode', version: 1 },
        properties: {
          'preserves-vector-representation': true,
          'template-rendering-intent': 'template',
        },
      },
      null,
      2,
    ) + '\n'
  );
}

/**
 * LE CHROMIUM DÉJÀ INSTALLÉ, retrouvé plutôt que réinstallé.
 *
 * Playwright refuse parfois de démarrer en disant « run npx playwright install »
 * alors que le navigateur est là : son registre et le cache ne s'accordent pas
 * toujours après une mise à jour. On lui donne donc le chemin, et on ne
 * télécharge rien — ce script doit tourner hors ligne.
 *
 * Aucun chemin n'est écrit en dur : on lit le cache de Playwright, celui que la
 * variable d'environnement désigne ou celui du système.
 */
function chromiumInstalle() {
  const cache =
    process.env.PLAYWRIGHT_BROWSERS_PATH ||
    path.join(process.env.HOME ?? '', 'Library/Caches/ms-playwright');
  let dossiers = [];
  try {
    dossiers = readdirSync(cache).filter((nom) => nom.startsWith('chromium-'));
  } catch {
    return undefined;
  }
  for (const dossier of dossiers.sort().reverse()) {
    for (const candidat of [
      'chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing',
      'chrome-mac/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing',
      'chrome-linux/chrome',
    ]) {
      const complet = path.join(cache, dossier, candidat);
      if (existsSync(complet)) return complet;
    }
  }
  return undefined;
}

const executablePath = chromiumInstalle();
const navigateur = await chromium.launch(executablePath ? { executablePath } : {});
const page = await navigateur.newPage();
const produits = [];

try {
  mkdirSync(path.join(CATALOGUE, 'Icones'), { recursive: true });
  writeFileSync(
    path.join(CATALOGUE, 'Contents.json'),
    JSON.stringify({ info: { author: 'xcode', version: 1 } }, null, 2) + '\n',
  );
  writeFileSync(
    path.join(CATALOGUE, 'Icones/Contents.json'),
    JSON.stringify({ info: { author: 'xcode', version: 1 }, properties: {} }, null, 2) + '\n',
  );

  for (const [nom, nomLucide] of Object.entries(ICONES)) {
    const dossier = path.join(CATALOGUE, 'Icones', `${nom}.imageset`);
    mkdirSync(dossier, { recursive: true });

    await page.setContent(
      `<html><body style="margin:0;padding:0">${await svg(nomLucide)}</body></html>`,
    );
    const pdf = await page.pdf({
      width: '24px',
      height: '24px',
      margin: { top: '0', right: '0', bottom: '0', left: '0' },
      printBackground: false,
      pageRanges: '1',
    });

    // LA VÉRIFICATION, EN TROIS TEMPS, parce qu'un faux vectoriel a l'air juste.
    //
    // 1. Pas d'objet image. Attention au piège : tout PDF déclare
    //    `/ProcSet [/PDF /Text /ImageB /ImageC /ImageI]`, un vestige qui
    //    contient le mot « Image » et ne veut rien dire. Ce qui compte est un
    //    XObject de sous-type Image.
    // 2. Des opérateurs de tracé dans le flux décompressé : `m`, `l`, `c`.
    //    Sans eux, le PDF est vide ou n'est qu'un cadre.
    // 3. Et la taille est affichée, pour qu'un jour où l'un d'eux passerait à
    //    trois cents kilo-octets, cela saute aux yeux en revue.
    const texte = pdf.toString('latin1');
    if (/\/Subtype\s*\/Image/.test(texte) || texte.includes('/XObject')) {
      throw new Error(
        `${nom} : Chromium a rastérisé l'icône (image dans le PDF). ` +
          `Ne pas livrer ce faux vectoriel — passer au programme CoreGraphics.`,
      );
    }
    const debut = texte.indexOf('stream');
    const fin = texte.indexOf('endstream');
    let flux = '';
    try {
      flux = inflateSync(pdf.subarray(debut + 7, fin)).toString('latin1');
    } catch {
      flux = texte.slice(debut, fin);
    }
    const traces = (flux.match(/\b[mlc]\b/g) ?? []).length;
    if (traces < 4) {
      throw new Error(
        `${nom} : le PDF ne contient presque aucun tracé (${traces} opérateurs). ` +
          `L'icône serait vide à l'écran.`,
      );
    }

    writeFileSync(path.join(dossier, `${nom}.pdf`), pdf);
    writeFileSync(path.join(dossier, 'Contents.json'), contenu(`${nom}.pdf`));
    produits.push({ nom, nomLucide, octets: pdf.length, traces });
  }

  // La licence voyage avec les fichiers : c'est la seule condition de l'ISC,
  // et c'est la même rigueur que pour les quatre licences de polices.
  mkdirSync(LICENCES, { recursive: true });
  copyFileSync(path.join(lucide, 'LICENSE'), path.join(LICENCES, 'Lucide-ISC.txt'));
} finally {
  await page.close();
  await navigateur.close();
}

const version = JSON.parse(readFileSync(path.join(lucide, 'package.json'), 'utf8')).version;
console.log(`Icônes depuis lucide-react ${version}, en PDF vectoriel :`);
for (const { nom, nomLucide, octets, traces } of produits) {
  console.log(
    `  ${nom.padEnd(10)} ← ${nomLucide.padEnd(14)} ${octets} octets, ${traces} tracés vectoriels`,
  );
}
console.log(`  licence ISC recopiée dans ${path.relative(racine, LICENCES)}/Lucide-ISC.txt`);
