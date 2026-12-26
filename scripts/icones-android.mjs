#!/usr/bin/env node
/**
 * LES ICÔNES DE BADGE POUR ANDROID — en dessins vectoriels, pas en images.
 *
 * Même source que le web et iOS : le paquet **lucide** installé. La géométrie
 * est LUE dans le paquet, jamais recopiée — c'est la seule façon qu'un même
 * `icon_name` donne le même pictogramme sur les trois clients, et que la
 * retouche d'une icône chez lucide arrive partout à la régénération.
 *
 * POURQUOI UN `VectorDrawable` ET NON UN PNG : une icône monochrome sur une
 * seule couche se dessine à toutes les densités depuis un seul fichier, et sa
 * couleur se pose à l'exécution par un token (`tint`), donc elle suit le mode
 * sombre. Un PNG demanderait cinq densités par icône et resterait figé.
 *
 * POURQUOI PAS CHROMIUM, à la différence de `ios-icones.mjs` : Android ne veut
 * pas un PDF mais un XML qui porte les mêmes chemins. Les icônes de badge de
 * lucide n'emploient que `path` et `circle` — c'est vérifié à chaque exécution,
 * et le script REFUSE une balise qu'il ne sait pas traduire plutôt que de
 * laisser un dessin incomplet.
 *
 * `badges.icon_name` est une DONNÉE qu'Aïda remplit : la liste ci-dessous est
 * celle des badges publiés, plus `award`, le repli du registre web pour un nom
 * qui n'a pas encore de dessin. Un badge s'affiche toujours avec une image,
 * c'est tout l'objet d'un badge.
 *
 * LA LICENCE ISC DE LUCIDE VOYAGE AVEC LES FICHIERS : elle est recopiée dans
 * `res/raw`, à côté des quatre licences de polices, et l'écran « Licences » de
 * l'espace parent l'affiche. C'est sa seule condition.
 *
 * Usage : node scripts/icones-android.mjs
 */
import { mkdirSync, readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
const destination = path.join(racine, 'apps/android/app/src/main/res/drawable');
const licences = path.join(racine, 'apps/android/app/src/main/res/raw');

/**
 * LES ICÔNES EMBARQUÉES. La clé est le nom lucide, donc ce que la base rend
 * dans `badges.icon_name` : une seconde table de correspondance serait une
 * chose de plus à tenir à jour (ADR 0051). `award` est le repli.
 */
const ICONES = ['sprout', 'target', 'compass', 'flame', 'book', 'medal', 'award'];

/**
 * LES QUATRE ONGLETS DU MODE ENFANT — les icônes du registre web
 * (`components/icon.tsx`). Préfixe à part : ce ne sont pas des badges.
 */
const ICONES_DE_NAVIGATION = ['house', 'list-checks', 'book-open', 'trending-up'];

/**
 * LE MENU DE L'ADMINISTRATION (ADR 0092), aux dessins du registre web.
 *
 * Celles que la navigation ou les badges dessinent déjà n'y sont pas : les
 * exercices, les leçons, les familles et les badges reprennent leur fichier.
 */
const ICONES_D_ADMINISTRATION = [
  'layout-dashboard',
  'file-text',
  'image',
  'upload',
  'layout-template',
  'circle-question-mark',
  'shapes',
  'graduation-cap',
  'tags',
  'languages',
  'face-slightly-smiling', // « Smile » du registre web, renommé par lucide
  'scroll-text',
  'flask-conical',
  'settings',
  'credit-card',
  'scale',
  'users',
  'shield-check',
];

/** Le paquet lucide installé, quelle que soit la version résolue par pnpm. */
function dossierLucide() {
  const pnpm = path.join(racine, 'node_modules/.pnpm');
  const entree = readdirSync(pnpm).find((nom) => nom.startsWith('lucide-react@'));
  if (!entree) throw new Error('lucide-react introuvable dans node_modules/.pnpm');
  return path.join(pnpm, entree, 'node_modules/lucide-react');
}

const lucide = dossierLucide();

/**
 * UN CERCLE, EN CHEMIN. `VectorDrawable` ne connaît que `pathData` : un cercle
 * s'y écrit en deux demi-arcs, et c'est exactement la même courbe.
 */
function cercleEnChemin({ cx, cy, r }) {
  const x = Number(cx);
  const y = Number(cy);
  const rayon = Number(r);
  return (
    `M${x - rayon},${y} a${rayon},${rayon} 0 1,0 ${rayon * 2},0 ` +
    `a${rayon},${rayon} 0 1,0 ${-rayon * 2},0`
  );
}

/** Un rectangle aux coins arrondis, en chemin : les quatre côtés, quatre arcs. */
function rectangleEnChemin({ x, y, width, height, rx = 0 }) {
  const r = Number(rx);
  const largeur = Number(width) - 2 * r;
  const hauteur = Number(height) - 2 * r;
  return (
    `M${Number(x) + r},${Number(y)} h${largeur} a${r},${r} 0 0,1 ${r},${r} ` +
    `v${hauteur} a${r},${r} 0 0,1 ${-r},${r} ` +
    `h${-largeur} a${r},${r} 0 0,1 ${-r},${-r} ` +
    `v${-hauteur} a${r},${r} 0 0,1 ${r},${-r} z`
  );
}

/** Les chemins d'une icône, dans l'ordre où lucide les dessine. */
async function chemins(nom) {
  const module = await import(path.join(lucide, 'dist/esm/icons', `${nom}.mjs`));
  return module.__iconData.node.map(([balise, attributs]) => {
    if (balise === 'path') return attributs.d;
    if (balise === 'circle') return cercleEnChemin(attributs);
    if (balise === 'rect') return rectangleEnChemin(attributs);
    if (balise === 'line')
      return `M${attributs.x1},${attributs.y1} L${attributs.x2},${attributs.y2}`;
    // Une balise inconnue laisserait un trou dans le dessin sans erreur : le
    // script s'arrête, et dit laquelle ajouter.
    throw new Error(
      `${nom} : balise « ${balise} » non traduite. Ajoute sa conversion dans ${import.meta.filename}.`,
    );
  });
}

/**
 * LE XML D'UNE ICÔNE. Les réglages de trait sont ceux de lucide (2, bouts et
 * jointures arrondis) et la couleur est posée à l'exécution : le fichier
 * déclare du noir, que `tint` remplace par un token.
 */
function vectorDrawable(nom, traces) {
  const corps = traces
    .map(
      (d) =>
        `    <path\n` +
        `        android:pathData="${d.replace(/"/g, '&quot;')}"\n` +
        `        android:strokeWidth="2"\n` +
        // LE TRAIT N'A PAS DE COULEUR PROPRE, et c'est voulu : `Icon` applique
        // `LocalContentColor` par-dessus, donc la couleur du conteneur. Un
        // `android:strokeColor` est néanmoins OBLIGATOIRE — sans lui, aapt
        // refuse le `VectorDrawable`. On passe donc par une référence de
        // ressource et non par un code hexadécimal, qu'aucune barrière de ce
        // dépôt n'accepte, et qu'aucun écran ne verrait jamais.
        `        android:strokeColor="@android:color/black"\n` +
        `        android:strokeLineCap="round"\n` +
        `        android:strokeLineJoin="round" />`,
    )
    .join('\n');

  return (
    `<?xml version="1.0" encoding="utf-8"?>\n` +
    `<!-- GÉNÉRÉ par scripts/icones-android.mjs depuis le paquet lucide — ne pas éditer.\n` +
    `     Icône « ${nom} », licence ISC (res/raw/licence_lucide_isc.txt). -->\n` +
    `<vector xmlns:android="http://schemas.android.com/apk/res/android"\n` +
    `    android:width="24dp"\n` +
    `    android:height="24dp"\n` +
    `    android:viewportWidth="24"\n` +
    // PAS DE `android:tint` : `?attr/colorControlNormal` vient d'AppCompat,
    // que cette application n'utilise pas (Compose seul), et aapt refuse
    // alors de lier le dessin. La teinte est posée à l'affichage par `Icon`,
    // qui prend `LocalContentColor` — donc la couleur du conteneur.
    `    android:viewportHeight="24">\n` +
    `${corps}\n` +
    `</vector>\n`
  );
}

/** La licence ISC du paquet, recopiée telle quelle. */
function copierLaLicence() {
  const source = ['LICENSE', 'LICENSE.md', 'license']
    .map((nom) => path.join(lucide, nom))
    .find((chemin) => existsSync(chemin));
  if (!source) throw new Error('licence de lucide introuvable dans le paquet installé');

  mkdirSync(licences, { recursive: true });
  const texte = readFileSync(source, 'utf8');
  writeFileSync(path.join(licences, 'licence_lucide_isc.txt'), texte);
  return texte.split('\n').length;
}

const dessinees = [];
mkdirSync(destination, { recursive: true });

const aDessiner = [
  ...ICONES.map((nom) => ['ic_badge_', nom]),
  ...ICONES_DE_NAVIGATION.map((nom) => ['ic_nav_', nom]),
  ...ICONES_D_ADMINISTRATION.map((nom) => ['ic_admin_', nom]),
];

for (const [prefixe, nom] of aDessiner) {
  const traces = await chemins(nom);
  // `[a-z0-9_]` : la contrainte des noms de ressources Android, et la raison du
  // préfixe — un nom de ressource ne peut pas commencer par un
  // chiffre et ne supporte pas le tiret.
  const fichier = `${prefixe}${nom.replace(/-/g, '_')}.xml`;
  writeFileSync(path.join(destination, fichier), vectorDrawable(nom, traces));
  dessinees.push(`${fichier} (${traces.length} tracé${traces.length > 1 ? 's' : ''})`);
}

const lignes = copierLaLicence();

console.log(`[icones-android] ${dessinees.length} icônes écrites dans res/drawable :`);
for (const ligne of dessinees) console.log(`  - ${ligne}`);
console.log(`[icones-android] licence ISC recopiée (${lignes} lignes) dans res/raw.`);
