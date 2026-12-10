#!/usr/bin/env node
/**
 * BARRIÈRE « LE LECTEUR N'EST JAMAIS MUET, ET LA VOIX MEURT AVEC L'ÉCRAN ».
 *
 * Deux défauts que seule la composition trahirait, et qu'aucun test sans
 * appareil ne voit. Ils sont tous les deux apparus au croisement des lots A8
 * (la lecture à voix haute) et A9 (« Relire le texte » pendant une série).
 *
 * 1. UN LECTEUR MUET. `LecteurEcran` prend cinq paramètres de voix. Les
 *    remplir avec `{}` compile, l'écran s'affiche, le bouton « Écouter »
 *    s'affiche aussi — et ne lit rien. C'est le défaut qu'on ne voit pas en
 *    relisant un diff : rien n'est cassé, il manque seulement ce qui fait
 *    l'écran. Le lot A8 a délibérément laissé ces paramètres SANS valeur par
 *    défaut pour qu'un nouvel appel refuse de compiler ; cette barrière tient
 *    la marche suivante, celle où l'on fait taire le compilateur avec `{}`.
 *
 * 2. UNE VOIX QUI SURVIT À SON ÉCRAN. `rememberVoix` lie un moteur de
 *    synthèse et le rend dans son `onDispose` — donc quand la fonction qui
 *    l'appelle quitte la composition. Créer la voix dans la fonction qui
 *    montre le lecteur, c'est garantir qu'elle se taise en sortant. La hisser
 *    d'un cran, dans une fonction qui reste composée derrière, c'est une voix
 *    qui continue de lire par-dessus l'écran suivant : la question d'une série,
 *    dans le cas de la relecture.
 *
 * CE QU'ELLE NE VOIT PAS, et il faut le dire : elle lit du texte, pas une
 * composition. Elle prouve le BRANCHEMENT, jamais le silence à l'exécution —
 * celui-là demande un appareil, et il a son épreuve dans
 * `VoixDeLaRelectureTest.kt`.
 */
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const RACINE = process.cwd();
const SOURCES = 'apps/android/app/src/main/kotlin';

/** Les paramètres de voix de `LecteurEcran`, et ce qu'ils font. */
const PARAMETRES_DE_VOIX = {
  onMot: 'toucher un mot ne le lirait pas',
  onEcouter: 'le bouton « Écouter » ne lirait pas la page',
  onArreterLaVoix: 'rien ne pourrait arrêter la voix',
};

function fichiersKotlin(dossier) {
  return readdirSync(dossier).flatMap((entree) => {
    const chemin = join(dossier, entree);
    if (statSync(chemin).isDirectory()) return fichiersKotlin(chemin);
    return chemin.endsWith('.kt') ? [chemin] : [];
  });
}

/** L'appel, de sa parenthèse ouvrante à sa fermante — imbriquées comprises. */
function appelComplet(source, depart) {
  let profondeur = 0;
  for (let fin = source.indexOf('(', depart); fin < source.length; fin += 1) {
    if (source[fin] === '(') profondeur += 1;
    if (source[fin] === ')') {
      profondeur -= 1;
      if (profondeur === 0) return { texte: source.slice(depart, fin + 1), fin };
    }
  }
  return { texte: source.slice(depart), fin: source.length };
}

/**
 * Les fonctions `@Composable` du fichier, chacune avec son corps.
 *
 * Le découpage se fait sur les annotations en début de ligne, parce que c'est
 * ainsi que le dépôt les écrit (ktlint l'impose). Une fonction imbriquée dans
 * une autre serait comptée avec elle — ce qui est le bon résultat ici : la
 * portée d'un `remember` suit la composition, pas la syntaxe.
 */
function composables(source) {
  const departs = [];
  const lignes = source.split('\n');
  let position = 0;
  for (const ligne of lignes) {
    if (ligne.startsWith('@Composable')) departs.push(position);
    position += ligne.length + 1;
  }
  return departs.map((depart, index) => ({
    depart,
    corps: source.slice(depart, departs[index + 1] ?? source.length),
    ligne: source.slice(0, depart).split('\n').length,
  }));
}

const fautes = [];

for (const chemin of fichiersKotlin(join(RACINE, SOURCES))) {
  const source = readFileSync(chemin, 'utf8');
  // La DÉFINITION de `LecteurEcran` n'est pas un appel : elle vit dans son
  // propre fichier, et c'est elle qui déclare ces paramètres.
  if (source.includes('public fun LecteurEcran(')) continue;
  if (!source.includes('LecteurEcran(')) continue;

  const blocs = composables(source);

  let depart = source.indexOf('LecteurEcran(');
  while (depart !== -1) {
    const { texte: appel, fin } = appelComplet(source, depart);
    const ligne = source.slice(0, depart).split('\n').length;
    const ou = `${relative(RACINE, chemin)}:${ligne}`;

    for (const [nom, consequence] of Object.entries(PARAMETRES_DE_VOIX)) {
      if (new RegExp(`\\b${nom}\\s*=\\s*\\{\\s*\\}`).test(appel)) {
        fautes.push(`${ou} — \`${nom} = {}\` : ${consequence}.`);
      }
    }

    const bloc = blocs.filter((b) => b.depart <= depart).pop();
    if (bloc && !bloc.corps.includes('rememberVoix(')) {
      fautes.push(
        `${ou} — le lecteur est montré par une fonction qui n'appelle pas` +
          ' `rememberVoix` : la voix survivrait à cet écran.',
      );
    }

    depart = source.indexOf('LecteurEcran(', fin);
  }
}

if (fautes.length > 0) {
  console.error('La voix du lecteur — branchements à corriger :\n');
  for (const faute of fautes) console.error(`  ${faute}`);
  console.error(
    '\nUn écran de lecture sans voix est un écran qui affiche « Écouter » et ne lit' +
      ' rien. Branchez `voix.lireUnMot`, `voix.lireLaPage` et `voix.arreter`, et' +
      ' créez la voix avec `rememberVoix(locale)` dans la fonction qui montre le' +
      " lecteur, pour qu'elle se taise en la quittant.",
  );
  process.exit(1);
}

console.log('La voix du lecteur : branchée partout, et elle meurt avec son écran.');
