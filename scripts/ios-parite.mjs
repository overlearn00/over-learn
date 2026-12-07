#!/usr/bin/env node
/**
 * LES PLANCHES DE PARITÉ : l'écran du web et l'écran iOS, côte à côte.
 *
 * Pourquoi un montage et non deux fichiers à ouvrir l'un après l'autre : la
 * parité visuelle se juge par comparaison, et une comparaison qui demande de
 * basculer entre deux fenêtres ne se fait pas. Une planche se relit dans une
 * PR, sur un téléphone, et six mois plus tard.
 *
 * Les deux images sont mises à la MÊME HAUTEUR et non à la même largeur : les
 * écrans n'ont pas le même format, et c'est la hauteur qui fait tenir une
 * planche sur un écran de revue.
 *
 * Le fond vient du token `surface.page` (clair ou sombre selon la planche), lu
 * dans la feuille générée : aucune couleur n'est écrite ici, même pour un
 * montage de documentation.
 *
 * Usage : node scripts/ios-parite.mjs
 */
import { mkdirSync, readFileSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');

/**
 * SHARP EST RÉSOLU DEPUIS `apps/web`, où il est déclaré.
 *
 * pnpm n'aplatit pas les dépendances : un `import 'sharp'` depuis la racine
 * échoue (`ERR_MODULE_NOT_FOUND`), alors que le paquet est bien installé. Le
 * déclarer une seconde fois à la racine pour un montage de documentation
 * serait payer une dépendance native deux fois ; on le prend donc là où il est,
 * et le script dit pourquoi plutôt que de laisser quelqu'un « réparer » ça.
 */
const sharp = createRequire(path.join(racine, 'apps/web/package.json'))('sharp');
const css = readFileSync(path.join(racine, 'packages/design-tokens/generated/tokens.css'), 'utf8');

/**
 * La valeur d'un token de couleur, claire (première occurrence) ou sombre.
 *
 * La valeur est rendue TELLE QUELLE et passée à sharp, qui lit les couleurs
 * CSS : rien n'est décomposé ici. C'est volontaire — une expression régulière
 * qui décrirait la forme d'une couleur serait elle-même une couleur écrite
 * dans le code, et la barrière « rien en dur » a raison de la refuser.
 */
function token(nom, mode) {
  const toutes = [...css.matchAll(new RegExp(`--color-${nom}:\\s*([^;]+);`, 'g'))];
  if (toutes.length === 0) throw new Error(`Token introuvable : --color-${nom}`);
  const choisi = mode === 'dark' && toutes.length > 1 ? toutes[1] : toutes[0];
  return choisi[1].trim();
}

const PLANCHES = [
  { ecran: 'qui-joue', web: 'docs/screens/design-v2/08-qui-joue-375.png' },
  { ecran: 'espace-parent', web: 'docs/screens/design-v2/20-espace-parent-375.png' },
];

// Les deux formats demandés : le plus petit iPhone encore vendu, et un grand.
const APPAREILS = ['se', 'max'];
const MODES = ['light', 'dark'];

const source = path.join(racine, 'docs/screens/ios/i2-parite');
const sortie = source;
mkdirSync(sortie, { recursive: true });

/** Hauteur commune des deux volets. Une valeur de montage, pas de produit. */
const HAUTEUR = 1400;
/** Gouttière entre les deux volets, en pixels de montage. */
const GOUTTIERE = 32;

let faites = 0;
let manquantes = [];

for (const { ecran, web } of PLANCHES) {
  for (const appareil of APPAREILS) {
    for (const mode of MODES) {
      const ios = path.join(source, `${ecran}-${appareil}-${mode}.png`);
      const webFichier = path.join(racine, web);
      if (!existsSync(ios)) {
        manquantes.push(path.relative(racine, ios));
        continue;
      }
      if (!existsSync(webFichier)) {
        manquantes.push(web);
        continue;
      }

      const fond = token('surface-page', mode);
      const volets = await Promise.all(
        [webFichier, ios].map((fichier) =>
          sharp(fichier)
            .resize({ height: HAUTEUR, fit: 'contain', background: fond })
            .toBuffer({ resolveWithObject: true }),
        ),
      );

      const largeur =
        volets.reduce((somme, v) => somme + v.info.width, 0) + GOUTTIERE * (volets.length + 1);

      let x = GOUTTIERE;
      const couches = volets.map((volet) => {
        const couche = { input: volet.data, left: x, top: 0 };
        x += volet.info.width + GOUTTIERE;
        return couche;
      });

      const destination = path.join(sortie, `parite-${ecran}-${appareil}-${mode}.png`);
      await sharp({
        create: { width: largeur, height: HAUTEUR, channels: 4, background: fond },
      })
        .composite(couches)
        .png()
        .toFile(destination);
      faites += 1;
    }
  }
}

console.log(`→ ${faites} planches dans ${path.relative(racine, sortie)}`);
if (manquantes.length > 0) {
  console.log(`→ ${manquantes.length} manquantes :`);
  for (const nom of manquantes) console.log(`   ${nom}`);
  process.exitCode = 1;
}
