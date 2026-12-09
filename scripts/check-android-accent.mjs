#!/usr/bin/env node
/**
 * BARRIÈRE « UN SEUL ACCENT PAR ÉCRAN » — côté Android.
 *
 * La charte d'Aïda réserve le corail au bouton qui fait avancer, et à lui seul
 * (CLAUDE.md). Material 3 ne le sait pas : il peint TOUT ce qui n'a pas reçu de
 * couleur explicite avec `colorScheme.primary`, c'est-à-dire le corail. Une
 * barre d'avancement posée sans paramètre de couleur devient donc un second
 * aplat d'accent, sans que personne n'ait écrit une seule couleur.
 *
 * C'est ce qui s'est produit sur l'écran de progression : le bouton
 * « S'entraîner » et la barre sous « Français » portaient le même corail.
 * Relevé à l'audit du lot A5, le 2026-12-09 — à l'œil, sur une capture, parce
 * qu'aucune barrière ne regardait là.
 *
 * Ce que cette barrière vérifie : tout `LinearProgressIndicator` du code
 * applicatif nomme SES couleurs (`color` et `trackColor`). Elle ne juge pas
 * lesquelles — ce sont les tokens `track.*` du dépôt, les mêmes que le web et
 * iOS — elle refuse seulement le silence, qui vaut corail.
 *
 * CE QU'ELLE NE VOIT PAS : un `CircularProgressIndicator` (l'attente d'un
 * écran vide, où il n'y a pas d'autre accent), ni un aplat corail posé
 * explicitement sur deux éléments du même écran. Pour cela il faudrait lire la
 * composition, pas le fichier.
 */
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const RACINE = process.cwd();
const SOURCES = 'apps/android/app/src/main/kotlin';

function fichiersKotlin(dossier) {
  return readdirSync(dossier).flatMap((entree) => {
    const chemin = join(dossier, entree);
    if (statSync(chemin).isDirectory()) return fichiersKotlin(chemin);
    return chemin.endsWith('.kt') ? [chemin] : [];
  });
}

const fautes = [];

for (const chemin of fichiersKotlin(join(RACINE, SOURCES))) {
  const source = readFileSync(chemin, 'utf8');
  let depart = source.indexOf('LinearProgressIndicator(');
  while (depart !== -1) {
    // L'appel va de la parenthèse ouvrante à sa fermante, parenthèses
    // imbriquées comprises : `progress = { ... }` en contient.
    let index = source.indexOf('(', depart);
    let profondeur = 0;
    let fin = index;
    for (; fin < source.length; fin += 1) {
      if (source[fin] === '(') profondeur += 1;
      if (source[fin] === ')') {
        profondeur -= 1;
        if (profondeur === 0) break;
      }
    }
    const appel = source.slice(depart, fin + 1);
    const manquants = ['color =', 'trackColor ='].filter((nom) => !appel.includes(nom));
    if (manquants.length > 0) {
      const ligne = source.slice(0, depart).split('\n').length;
      fautes.push(
        `${relative(RACINE, chemin)}:${ligne} — barre d'avancement sans ${manquants.join(' ni ')}` +
          ` : Material la peindrait en corail, l'accent du bouton.`,
      );
    }
    depart = source.indexOf('LinearProgressIndicator(', fin);
  }
}

if (fautes.length > 0) {
  console.error("Un seul accent par écran — barres d'avancement à corriger :\n");
  for (const faute of fautes) console.error(`  ${faute}`);
  console.error(
    '\nDonnez-leur `color = LocalPalette.current.pisteRemplissage` et' +
      ' `trackColor = LocalPalette.current.pisteFond`.',
  );
  process.exit(1);
}

console.log("Un seul accent par écran : aucune barre d'avancement ne tombe dans le corail.");
