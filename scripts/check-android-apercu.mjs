#!/usr/bin/env node
/**
 * BARRIÈRE « L'APERÇU NE MENT PAS » — un seul rendu de lecture sur Android.
 *
 * POURQUOI ELLE EXISTE (lot A10). L'écran « Mon confort de lecture » montre une
 * PHRASE D'EXEMPLE (`child.settings.sample`). Ce n'est pas une décoration :
 * c'est le seul moyen pour un enfant de voir ce qu'il règle. « Espace entre les
 * lignes » ne dit rien à un enfant de CM1 ; une phrase qui s'écarte sous ses
 * yeux, si.
 *
 * Et c'est exactement ce qui rend cet écran dangereux. Un aperçu APPROCHANT est
 * pire qu'une absence d'aperçu : l'enfant choisit son réglage sur ce qu'il
 * voit, puis ouvre un texte qui ne lui ressemble pas. Il ne saura pas que
 * l'aperçu avait tort — il conclura que l'application fait n'importe quoi.
 *
 * Le remède tient en une phrase : **il n'y a qu'un rendu de lecture, et les
 * deux écrans l'emploient**. Pas deux rendus qui se ressemblent — un seul.
 *
 * Ce que cette barrière refuse, et chaque règle est née d'une façon réaliste de
 * se tromper :
 *
 *   1. UN SECOND RENDU. Un écran qui fabrique lui-même un style à partir du
 *      confort (`fontSize`, `lineHeight`, `letterSpacing`) au lieu d'appeler le
 *      rendu partagé. C'est la faute la plus facile à commettre : six lignes de
 *      `TextStyle`, et elles ont l'air justes le jour où on les écrit.
 *   2. UN APERÇU QUI NE SUIT PAS LE RÉGLAGE EN COURS. La phrase d'exemple
 *      rendue avec les défauts (`ConfortDeLecture.DEFAUT`) plutôt qu'avec le
 *      confort affiché : un aperçu immobile, c'est-à-dire un mensonge entier.
 *   3. UNE PHRASE D'EXEMPLE ÉCRITE EN DUR. Elle vient de `ui_strings` comme
 *      tout le reste — Aïda doit pouvoir la changer.
 *
 * CE QU'ELLE NE VOIT PAS, dit franchement : elle lit du TEXTE, pas un rendu.
 * Elle prouve que les deux écrans passent par le même code ; elle ne prouve pas
 * qu'un `Text` de Compose grandit vraiment. Cela se mesure, et c'est
 * `ReglagesEnfantEcranTest` qui le mesure — sur un appareil. L'arithmétique du
 * rendu, elle, se prouve en JVM (`ReglagesDeLEnfantTest`).
 *
 * Usage : node scripts/check-android-apercu.mjs
 */
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const RACINE = process.cwd();
const SOURCES = 'apps/android/app/src/main/kotlin';

/** LE SEUL fichier autorisé à fabriquer un style de lecture. */
const RENDU = 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/TexteDeLecture.kt';

/** Les deux écrans qui doivent l'employer, et ce qu'ils rendent. */
const ECRANS = [
  {
    chemin: 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/LecteurEcran.kt',
    quoi: 'la page que lit un enfant',
  },
  {
    chemin: 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ReglagesEnfantEcran.kt',
    quoi: "la phrase d'exemple de l'écran de réglages",
  },
];

const APERCU = 'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ReglagesEnfantEcran.kt';

/** Les propriétés qui, posées à côté d'un confort, fabriquent un second rendu. */
const PROPRIETES = ['fontSize', 'lineHeight', 'letterSpacing'];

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
      if (profondeur === 0) return source.slice(depart, fin + 1);
    }
  }
  return source.slice(depart);
}

function lire(chemin) {
  try {
    return readFileSync(join(RACINE, chemin), 'utf8');
  } catch {
    fautes.push(`${chemin} : fichier introuvable — barrière à relire.`);
    return null;
  }
}

const fautes = [];

// ---------------------------------------------------------------------------
// 1. UN SEUL RENDU DE LECTURE
// ---------------------------------------------------------------------------

for (const chemin of fichiersKotlin(join(RACINE, SOURCES))) {
  const relatif = relative(RACINE, chemin);
  if (relatif === RENDU) continue;
  const source = readFileSync(chemin, 'utf8');
  if (!source.includes('ConfortDeLecture')) continue;
  const posees = PROPRIETES.filter((nom) => new RegExp(`\\b${nom}\\s*=`).test(source));
  if (posees.length > 0) {
    fautes.push(
      `${relatif} : pose ${posees.join(', ')} à côté d'un ConfortDeLecture — ` +
        `c'est un SECOND rendu de lecture. Appelez \`TexteDeLecture(…)\` (${RENDU}).`,
    );
  }
}

// ---------------------------------------------------------------------------
// 2. LES DEUX ÉCRANS L'EMPLOIENT
// ---------------------------------------------------------------------------

for (const { chemin, quoi } of ECRANS) {
  const source = lire(chemin);
  if (source === null) continue;
  if (!source.includes('TexteDeLecture(')) {
    fautes.push(
      `${chemin} : n'appelle plus \`TexteDeLecture\`, alors qu'il rend ${quoi}. ` +
        "Les deux écrans doivent passer par le MÊME rendu, sinon l'aperçu cesse de " +
        'suivre le texte sans que rien ne le dise.',
    );
  }
}

// ---------------------------------------------------------------------------
// 3. L'APERÇU SUIT LE CONFORT EN COURS, ET SA PHRASE VIENT DE `ui_strings`
// ---------------------------------------------------------------------------

const apercu = lire(APERCU);
if (apercu !== null) {
  const depart = apercu.indexOf('TexteDeLecture(');
  if (depart !== -1) {
    const appel = appelComplet(apercu, depart);
    if (/confort\s*=\s*ConfortDeLecture\.DEFAUT/.test(appel)) {
      fautes.push(
        `${APERCU} : la phrase d'exemple est rendue avec ConfortDeLecture.DEFAUT. ` +
          "Un aperçu qui ne bouge pas quand l'enfant règle est pire qu'une absence " +
          "d'aperçu : il croira avoir réglé quelque chose.",
      );
    }
    if (!/corps\s*=\s*texte\(/.test(appel)) {
      fautes.push(
        `${APERCU} : la phrase d'exemple ne vient pas de \`texte(…)\`, donc pas de ` +
          "`ui_strings`. Aucun texte d'interface n'est écrit dans le code, et Aïda doit " +
          'pouvoir changer cette phrase.',
      );
    }
  }
}

// ---------------------------------------------------------------------------

if (fautes.length > 0) {
  console.error("Barrière « l'aperçu ne mentit pas » : " + fautes.length + ' faute(s).\n');
  for (const faute of fautes) console.error('  • ' + faute + '\n');
  console.error(
    "La décision est dans l'en-tête de TexteDeLecture.kt : il n'y a QU'UN rendu de" +
      " lecture, et la phrase d'exemple de l'écran de réglages est rendue par lui, avec" +
      " le confort affiché. C'est ce qui fait qu'un enfant retrouve dans son texte ce" +
      " qu'il a vu dans l'aperçu.",
  );
  process.exit(1);
}

console.log(
  "Barrière « l'aperçu ne mentit pas » : un seul rendu de lecture, employé par le" +
    " lecteur et par la phrase d'exemple, avec le confort en cours.",
);
