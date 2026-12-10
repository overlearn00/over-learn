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
 * ELLE TIENT AUSSI LES ÉCRANS SANS ACCENT (lot A10). Certains écrans n'ont PAS
 * de « bouton qui fait avancer », et leur absence de corail est une décision,
 * pas un oubli : sans elle écrite quelque part, le lot suivant la lit comme un
 * trou à combler. L'écran « Mon confort de lecture » est le premier du genre —
 * chaque geste y est enregistré au moment où il est fait, il n'y a rien à
 * valider, et le seul candidat au corail serait la SORTIE de l'écran.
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

/**
 * LES ÉCRANS QUI N'ONT AUCUN GESTE PRINCIPAL, et pourquoi.
 *
 * `BoutonPrincipal` EST le corail (il remplit `colorScheme.primary`). Un écran
 * de cette liste n'en porte aucun, et la raison est écrite ici plutôt que dans
 * un commentaire que personne ne relit avant d'ajouter un bouton.
 */
const SANS_ACCENT = [
  {
    chemin: 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ReglagesEnfantEcran.kt',
    pourquoi:
      "« Mon confort de lecture » n'a pas de geste qui fait avancer : chaque réglage" +
      " est enregistré au moment où il est fait (`set_reading_preferences`), il n'y a" +
      " rien à valider, et rien n'attend l'enfant plus loin. Un bouton corail y" +
      ' désignerait un geste principal inexistant — et le seul candidat, « Retour »,' +
      " mettrait l'accent sur la SORTIE d'un écran.",
  },
  {
    chemin: 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/BadgesEcran.kt',
    pourquoi:
      'La galerie des badges SE REGARDE : elle ne fait rien avancer, ni garnie, ni' +
      " vide. Le lot A11 y a posé un état vide — « Aucun badge pour l'instant. Le" +
      " premier arrive vite. » — et s'est posé la question du corail, parce qu'un" +
      ' état vide propose souvent une sortie. La réponse est non, pour deux raisons :' +
      " la sortie d'un écran n'est pas un geste qui fait avancer, et le vide de cet" +
      " écran ne se règle par AUCUN geste de l'enfant — il tient à ce qu'Aïda a" +
      " publié. Un bouton corail y promettrait une action qui n'existe pas." +
      " L'écran de progression est le contre-exemple utile : son vide — « Rien" +
      ' encore. Fais un exercice, et ça se remplira. » — SE règle par un geste, et' +
      " c'est « S'entraîner » qui porte l'accent.",
  },
];

const fautes = [];

for (const { chemin, pourquoi } of SANS_ACCENT) {
  let source;
  try {
    source = readFileSync(join(RACINE, chemin), 'utf8');
  } catch {
    fautes.push(`${chemin} : fichier introuvable — barrière à relire.`);
    continue;
  }
  const depart = source.indexOf('BoutonPrincipal(');
  if (depart !== -1) {
    const ligne = source.slice(0, depart).split('\n').length;
    fautes.push(
      `${chemin}:${ligne} — \`BoutonPrincipal\` sur un écran déclaré sans accent.\n` +
        `      ${pourquoi}\n` +
        '      Si cet écran a vraiment gagné un geste principal, retirez-le de' +
        ' SANS_ACCENT dans ce script, en écrivant lequel.',
    );
  }
}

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
  console.error('Un seul accent par écran — ' + fautes.length + ' faute(s) :\n');
  for (const faute of fautes) console.error(`  ${faute}`);
  console.error(
    "\nUne barre d'avancement sans couleur se peint en corail : donnez-lui" +
      ' `color = LocalPalette.current.pisteRemplissage` et' +
      ' `trackColor = LocalPalette.current.pisteFond`.',
  );
  process.exit(1);
}

console.log(
  "Un seul accent par écran : aucune barre d'avancement ne tombe dans le corail, et" +
    ` ${SANS_ACCENT.length} écran(s) déclaré(s) sans geste principal n'en portent aucun.`,
);
