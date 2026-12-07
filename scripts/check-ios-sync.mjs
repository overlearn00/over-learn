#!/usr/bin/env node
/**
 * BARRIÈRE : les fichiers que le paquet Swift doit avoir en double sont-ils
 * identiques à leur source ?
 *
 * Trois fichiers générés ou partagés vivent à deux endroits, et chaque fois
 * pour la même raison : un paquet Swift ne lit pas en dehors de son dossier,
 * et SwiftPM COPIE un lien symbolique au lieu de le suivre (vérifié : les
 * polices liées arrivaient dans le bundle en liens cassés). Donc :
 *
 *   - `fallback.fr.json`, écrit par `pnpm i18n:pull` aux DEUX endroits ;
 *   - les dix fichiers de police et les quatre textes de licence, recopiés
 *     depuis `apps/web/app/fonts/` — les mêmes fichiers que le web sert, à
 *     l'octet près (ADR 0052 : on embarque les fichiers amont NON MODIFIÉS).
 *
 * Ce que ce script empêche : qu'une des deux copies change seule. Une police
 * mise à jour côté web et pas côté iOS donnerait deux rendus différents du même
 * produit, et personne ne le verrait avant une capture d'écran.
 *
 * `Tokens.swift`, lui, n'est PAS copié : c'est un lien symbolique vers
 * `packages/design-tokens/generated/Tokens.swift`, et il marche parce que le
 * compilateur lit un FICHIER SOURCE (pas une ressource à copier). Le script
 * vérifie quand même que le lien pointe toujours au bon endroit.
 */
import { readFileSync, readdirSync, realpathSync, existsSync, lstatSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';

const ROOT = process.cwd();
const KIT = 'apps/ios/OverlearnKit/Sources/OverlearnKit';

const problems = [];

/** Deux fichiers, octet pour octet. */
function sameBytes(a, b) {
  if (!existsSync(join(ROOT, a))) return `absent : ${a}`;
  if (!existsSync(join(ROOT, b))) return `absent : ${b}`;
  return readFileSync(join(ROOT, a)).equals(readFileSync(join(ROOT, b))) ? null : `diffère : ${b}`;
}

// 1. Le repli français, écrit deux fois par pnpm i18n:pull.
const fallback = sameBytes('packages/i18n/fallback.fr.json', `${KIT}/Resources/fallback.fr.json`);
if (fallback) {
  problems.push(
    `${fallback} — relancer \`pnpm i18n:pull\`, qui écrit les deux copies. ` +
      "Sans cela, l'application iOS afficherait d'autres textes que le web au premier lancement.",
  );
}

/**
 * LES LICENCES QUI NE VIENNENT PAS DES POLICES.
 *
 * Le dossier `Licences` du paquet iOS porte d'abord les quatre textes des
 * polices, recopiés du web. Il porte aussi, depuis I2, la licence ISC de
 * lucide : les icônes de l'application sont imprimées depuis ce paquet
 * (`pnpm ios:icones`), et l'ISC n'a qu'une condition — que son avis voyage avec
 * les fichiers.
 *
 * Sa source n'est pas `apps/web/app/fonts/licences` mais le paquet installé :
 * c'est donc à lui qu'on la compare, pour qu'une mise à jour de lucide qui
 * changerait l'avis ne passe pas inaperçue.
 */
const LICENCES_HORS_POLICES = {
  'Lucide-ISC.txt': { paquet: 'lucide-react', fichier: 'LICENSE' },
};

/** Le dossier d'un paquet installé, quelle que soit la version résolue par pnpm. */
function dossierDuPaquet(nom) {
  const pnpmDir = join(ROOT, 'node_modules/.pnpm');
  const entry = readdirSync(pnpmDir).find((name) => name.startsWith(`${nom}@`));
  return entry ? join('node_modules/.pnpm', entry, 'node_modules', nom) : null;
}

for (const [fichier, { paquet, fichier: amont }] of Object.entries(LICENCES_HORS_POLICES)) {
  const embarque = `${KIT}/Resources/Licences/${fichier}`;
  if (!existsSync(join(ROOT, embarque))) continue;
  const dossier = dossierDuPaquet(paquet);
  if (!dossier) {
    problems.push(
      `${embarque} : le paquet ${paquet} n'est pas installé, sa licence ne peut pas être vérifiée. ` +
        'Lancer `pnpm install`.',
    );
    continue;
  }
  const difference = sameBytes(join(dossier, amont), embarque);
  if (difference) {
    problems.push(
      `${difference} — la licence de ${paquet} a changé en amont : relancer \`pnpm ios:icones\`, ` +
        "qui la recopie avec les icônes. L'ISC exige que son avis voyage avec les fichiers.",
    );
  }
}

// 2. Les polices et les licences, recopiées depuis le web.
for (const [source, destination] of [
  ['apps/web/app/fonts', `${KIT}/Resources/Fonts`],
  ['apps/web/app/fonts/licences', `${KIT}/Resources/Licences`],
]) {
  const extension = destination.endsWith('Fonts') ? '.woff2' : '.txt';
  const sourceFiles = readdirSync(join(ROOT, source)).filter((f) => f.endsWith(extension));
  const destinationFiles = readdirSync(join(ROOT, destination)).filter((f) =>
    f.endsWith(extension),
  );

  for (const file of sourceFiles) {
    const difference = sameBytes(join(source, file), join(destination, file));
    if (difference) problems.push(`${difference} — recopier depuis ${source}/${file}.`);
  }
  for (const file of destinationFiles) {
    // Les licences qui ont leur propre source sont vérifiées plus haut : le
    // web ne les sert pas depuis ce dossier, et c'est normal.
    if (LICENCES_HORS_POLICES[file]) continue;
    if (!sourceFiles.includes(file)) {
      problems.push(
        `${join(destination, file)} n'existe pas dans ${source} : un fichier embarqué que le web ne sert pas.`,
      );
    }
  }
}

// 3. Le lien symbolique des tokens générés.
const link = `${KIT}/Tokens/Tokens.swift`;
const expected = resolve(ROOT, 'packages/design-tokens/generated/Tokens.swift');
if (!existsSync(join(ROOT, link))) {
  problems.push(`${link} absent : il doit être un lien vers ${relative(ROOT, expected)}.`);
} else if (!lstatSync(join(ROOT, link)).isSymbolicLink()) {
  problems.push(
    `${link} n'est plus un lien symbolique : un second fichier de tokens à garder à jour (ADR 0045).`,
  );
} else if (realpathSync(join(ROOT, link)) !== expected) {
  problems.push(`${link} pointe ailleurs que vers ${relative(ROOT, expected)}.`);
}

if (problems.length > 0) {
  console.error('Fichiers du paquet iOS désynchronisés :');
  for (const problem of problems) console.error(`  - ${problem}`);
  process.exit(1);
}

console.log('iOS : repli français, polices, licences et lien des tokens synchronisés.');
