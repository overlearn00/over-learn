#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI GARDE LA CONNEXION AUTOMATIQUE DE RECETTE SOUS `#if DEBUG`.
 *
 * Le chemin A de `docs/ios/recette-compte-ephemere.md` donne à l'application
 * une connexion automatique : trois variables d'environnement posées par
 * `scripts/recette-ios.sh`, et l'application démarre déjà connectée, sans que
 * personne ne tape rien. Le document le dit sans détour : « un chemin de
 * connexion automatique est une porte dérobée s'il s'échappe ». Ses trois
 * clous sont `#if DEBUG`, le refus de s'armer hors de l'hôte configuré, et
 * CETTE BARRIÈRE.
 *
 * Pourquoi une barrière et non une relecture : `#if DEBUG` se perd par
 * accident, pas par malveillance. Il suffit qu'un jour quelqu'un déplace une
 * fonction de deux lignes, ou retire un `#endif` de trop en résolvant un
 * conflit, pour que le chemin existe dans le binaire signé qu'une famille
 * installe. Personne ne le verrait : l'application se comporterait exactement
 * pareil tant que les variables sont absentes.
 *
 * CE QU'ELLE CONTRÔLE : toute mention, dans un fichier Swift d'`apps/ios`, de
 * l'un des symboles surveillés ci-dessous doit se trouver dans une branche
 * `#if DEBUG` ACTIVE. Le `#else` d'un `#if DEBUG` compte comme dehors, et c'est
 * le piège que cette barrière attrape en plus d'un simple `grep` : du code
 * placé là est compilé en Release, précisément.
 *
 * CE QU'ELLE NE CONTRÔLE PAS, et qui est tenu ailleurs : que les gardes
 * d'exécution (forme de l'adresse, égalité de l'hôte) soient justes. C'est le
 * travail de `RecetteSignInTests`, qui met chacun en défaut.
 *
 * Usage : node scripts/check-ios-recette-debug.mjs
 */
import { readdirSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
const source = path.join(racine, 'apps', 'ios');

/**
 * LES SYMBOLES SURVEILLÉS.
 *
 * Les trois noms de variables d'environnement ET les deux types : surveiller
 * les seules variables laisserait passer un appel à `RecetteAutoSignIn.step`
 * recopié hors du `#if`, qui est exactement la fuite qu'on redoute. Les
 * chaînes sont cherchées littéralement, donc un symbole reconstruit par
 * concaténation échapperait — mais il échapperait aussi à la lecture humaine,
 * et ce n'est plus un accident à ce moment-là.
 */
const SURVEILLES = [
  'OL_RECETTE_EMAIL',
  'OL_RECETTE_PASSWORD',
  'OL_RECETTE_HOST',
  'RecetteAutoSignIn',
  'RecetteCredentials',
];

/** Les sorties de compilation : ni écrites ni relues par personne. */
const IGNORES = new Set(['.build', '.swiftpm', 'DerivedData', 'Overlearn.xcodeproj']);

function fichiersSwift(dossier) {
  const out = [];
  for (const nom of readdirSync(dossier)) {
    if (IGNORES.has(nom)) continue;
    const complet = path.join(dossier, nom);
    if (statSync(complet).isDirectory()) {
      out.push(...fichiersSwift(complet));
    } else if (nom.endsWith('.swift')) {
      out.push(complet);
    }
  }
  return out;
}

/**
 * EST-ON DANS UNE BRANCHE `#if DEBUG` ACTIVE, ligne par ligne ?
 *
 * Une pile, et non un booléen : les `#if` s'imbriquent, et un `#if DEBUG`
 * contenu dans un `#if os(iOS)` protège tout autant. On rend vrai dès qu'une
 * seule entrée de la pile est un `#if DEBUG` dont on lit la branche PRISE.
 *
 * `#else` retourne la branche courante — c'est tout l'intérêt : le `#else`
 * d'un `#if DEBUG` est compilé en Release, donc il ne protège rien. Un
 * `#elseif` ouvre une branche qui n'est plus celle du `#if` d'origine, et
 * aucune de nos conditions ne vaut `DEBUG` : il la ferme donc.
 */
function lignesProtegees(contenu) {
  const lignes = contenu.split('\n');
  const protegee = new Array(lignes.length).fill(false);
  /** @type {{debug: boolean, dansElse: boolean}[]} */
  const pile = [];

  const actif = () => pile.some((cadre) => cadre.debug && !cadre.dansElse);

  lignes.forEach((ligne, index) => {
    const nu = ligne.trim();

    if (nu.startsWith('#if ')) {
      // `#if DEBUG` et lui seul. `#if !DEBUG` ne protège rien, et
      // `#if DEBUG || X` protégerait moins qu'il n'en a l'air : les deux sont
      // traités comme « pas DEBUG », ce qui FERME au lieu d'ouvrir. Un doute
      // fait échouer la barrière, il ne l'endort pas.
      pile.push({ debug: nu === '#if DEBUG', dansElse: false });
      return;
    }
    if (nu === '#else' && pile.length > 0) {
      pile[pile.length - 1].dansElse = true;
      return;
    }
    if (nu.startsWith('#elseif') && pile.length > 0) {
      pile[pile.length - 1].dansElse = true;
      return;
    }
    if (nu === '#endif') {
      pile.pop();
      return;
    }

    protegee[index] = actif();
  });

  if (pile.length > 0) {
    // Un `#if` jamais refermé : le fichier ne compile pas, mais la barrière
    // doit le DIRE plutôt que de rendre un verdict calculé sur une pile
    // déséquilibrée.
    return { protegee, desequilibre: pile.length };
  }
  return { protegee, desequilibre: 0 };
}

const fautes = [];
let fichiersLus = 0;
let mentions = 0;

for (const fichier of fichiersSwift(source)) {
  const contenu = readFileSync(fichier, 'utf8');
  if (!SURVEILLES.some((symbole) => contenu.includes(symbole))) continue;

  fichiersLus += 1;
  const relatif = path.relative(racine, fichier);
  const { protegee, desequilibre } = lignesProtegees(contenu);

  if (desequilibre > 0) {
    fautes.push(
      `${relatif} : ${desequilibre} directive(s) « #if » jamais refermée(s). ` +
        `Le verdict de cette barrière n'a plus de sens sur un fichier déséquilibré.`,
    );
  }

  contenu.split('\n').forEach((ligne, index) => {
    const symbole = SURVEILLES.find((candidat) => ligne.includes(candidat));
    if (!symbole) return;
    mentions += 1;
    if (protegee[index]) return;
    fautes.push(
      `${relatif}:${index + 1} : « ${symbole} » hors d'un « #if DEBUG » actif.\n` +
        `      ${ligne.trim()}`,
    );
  });
}

if (fautes.length > 0) {
  console.error('Barrière « connexion automatique de recette » : la construction échoue.\n');
  for (const faute of fautes) console.error(`  ✗ ${faute}`);
  console.error(
    `\n${fautes.length} problème(s). Ce chemin connecte l'application SANS QUE PERSONNE NE TAPE RIEN :\n` +
      "hors « #if DEBUG », il existe dans le binaire signé qu'une famille installe. Le « #else »\n" +
      "d'un « #if DEBUG » est DEHORS — il est compilé en Release. Voir le fichier\n" +
      'apps/ios/OverlearnKit/Sources/OverlearnKit/API/RecetteSignIn.swift, et le chemin A de\n' +
      'docs/ios/recette-compte-ephemere.md.',
  );
  process.exit(1);
}

if (fichiersLus === 0) {
  console.error(
    'Barrière « connexion automatique de recette » : AUCUN fichier ne mentionne les symboles\n' +
      `surveillés (${SURVEILLES.join(', ')}). Une barrière qui ne garde rien ne protège rien :\n` +
      'si le chemin a été retiré, retirer aussi cette barrière et sa ligne de « pnpm guards ».',
  );
  process.exit(1);
}

console.log(
  `Barrière « connexion automatique de recette » : ${mentions} mention(s) dans ${fichiersLus} fichier(s), ` +
    'toutes sous « #if DEBUG ».',
);
