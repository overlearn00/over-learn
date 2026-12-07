#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI EMPÊCHE UN ÉCRAN DE PARTIR MUET.
 *
 * Décision d'Ibrahima du 2026-12-07 : « a Release build must never show an
 * empty title ». Le traducteur rend la CLÉ en DEBUG et une CHAÎNE VIDE en
 * Release — un identifiant technique n'a rien à faire sous les yeux d'un
 * parent. Mais la chaîne vide a un défaut : elle ne se voit pas. Trois écrans
 * de la phase I2 sont partis muets sans que personne ne le remarque, dont
 * celui des licences, que l'OFL nous impose d'afficher.
 *
 * Ce script ferme le trou à la SOURCE : si une clé citée par le code iOS n'est
 * pas dans le repli français généré, il ÉCHOUE. Pas un avertissement dans un
 * journal que personne ne lit : un code de sortie non nul, dans `pnpm guards`,
 * donc dans `pnpm verify`, donc dans le travail `quality` de la CI.
 *
 * CE QU'IL NE FAIT PAS, ET POURQUOI C'EST VOULU.
 *
 * 1. Il ne parle ni à la base ni au réseau. Il lit le repli GÉNÉRÉ, qui est la
 *    photo de la base commitée dans le dépôt : la barrière tourne donc sur une
 *    machine hors ligne, et dans une CI Linux, en quelques secondes.
 * 2. Il n'invente aucun texte de remplacement. Une clé qui manque est une clé
 *    à écrire en base, pas une phrase à coder en dur — c'est exactement le
 *    défaut que ce projet refuse.
 *
 * LES CLÉS FABRIQUÉES À L'EXÉCUTION sont le point où ce genre de barrière rate
 * sa cible. `OverlearnErrorKeys` construit `error.<code>` par interpolation :
 * une lecture purement textuelle ne verrait pas ces clés, ou crierait sur une
 * chaîne à trous. Elles sont donc DÉCLARÉES dans `apps/ios/cles-dynamiques.json`
 * avec leur raison, et la déclaration est vérifiée elle aussi : un préfixe qui
 * ne correspond à aucune clé réelle fait échouer la barrière, parce qu'un
 * préfixe mort couvrirait n'importe quoi. Et une chaîne à trous qui ne commence
 * par AUCUN préfixe déclaré la fait échouer également — sans quoi il suffirait
 * d'écrire une clé par interpolation pour sortir de la surveillance.
 *
 * Usage : node scripts/check-ios-keys.mjs
 */
import { readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
/**
 * LE REPLI QUI COMPTE EST CELUI QUE L'APPLICATION EMBARQUE.
 *
 * Il y a deux exemplaires du repli français : celui du paquet partagé
 * (`packages/i18n`) et celui des ressources d'`OverlearnKit`. Le second est le
 * seul que l'application lit à l'exécution, donc le seul qui puisse laisser un
 * écran muet — une barrière doit mesurer la chose qu'elle protège, pas sa
 * copie.
 *
 * Les deux sont tenus égaux par `pnpm ios:sync`, mais le travail `quality` de
 * la CI n'appelle que `pnpm guards`. Cette barrière vérifie donc elle-même
 * l'égalité : sans cela, sa garantie reposerait en CI sur une hypothèse que
 * rien ne contrôle, et un exemplaire iOS périmé passerait au vert.
 */
const REPLI = path.join(
  racine,
  'apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/fallback.fr.json',
);
const REPLI_PARTAGE = path.join(racine, 'packages/i18n/fallback.fr.json');
const DECLARATION = path.join(racine, 'apps/ios/cles-dynamiques.json');
const SOURCES = ['apps/ios/Overlearn', 'apps/ios/OverlearnKit/Sources'];

/** Une chaîne qui a la FORME d'une clé : `famille.sous.partie`. */
const FORME_DE_CLE = /"([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9_]+)+)"/g;
/** Une chaîne à trous : `"error.\(code)"`. */
const CLE_FABRIQUEE = /"([a-z][A-Za-z0-9.]*)\\\(/g;

/**
 * LES FICHIERS GÉNÉRÉS SONT HORS CHAMP, et il fallait s'en apercevoir tôt.
 *
 * `Tokens.swift` est un lien vers le fichier produit par `pnpm tokens:build`,
 * et ses littéraux (`surface.page`, `avatar.skin.1`) sont des NOMS DE TOKENS,
 * pas des clés de texte. Sans cette exclusion la barrière criait soixante fois
 * à tort au premier essai — et une barrière qui crie à tort est une barrière
 * que quelqu'un désactive. La règle ne nomme aucun chemin : elle reconnaît
 * l'en-tête que les générateurs du dépôt écrivent réellement.
 *
 * LA LIGNE ENTIÈRE, ET NON LE MOT SEUL. Un fichier écrit à la main dont un
 * commentaire d'en-tête parlerait du générateur sortirait du champ en silence
 * si le mot « GÉNÉRÉ » suffisait. Le marqueur est donc la ligne complète des
 * générateurs (`// GÉNÉRÉ depuis <source> — ne pas éditer.`), en première
 * position du fichier.
 *
 * ET L'EXCLUSION SE VOIT. Les fichiers écartés sont NOMMÉS à chaque exécution,
 * comme les exceptions de `cles-dynamiques.json` portent leur raison : une
 * exclusion qu'on lit est une exclusion qu'on peut contester.
 */
const EN_TETE_GENERE = /^\s*(?:\/\/|\/\*|#)\s*GÉNÉRÉ depuis .+ — ne pas éditer\./m;

function estGenere(source) {
  return EN_TETE_GENERE.test(source.split('\n').slice(0, 5).join('\n'));
}

function fichiersSwift(dossier) {
  const trouves = [];
  for (const entree of readdirSync(dossier)) {
    const complet = path.join(dossier, entree);
    if (statSync(complet).isDirectory()) {
      trouves.push(...fichiersSwift(complet));
    } else if (entree.endsWith('.swift')) {
      trouves.push(complet);
    }
  }
  return trouves;
}

const repliBrut = readFileSync(REPLI, 'utf8');
const repli = JSON.parse(repliBrut);
const declaration = JSON.parse(readFileSync(DECLARATION, 'utf8'));
const prefixes = declaration.prefixesDynamiques ?? [];
const pasDesCles = new Set((declaration.pasDesCles ?? []).map((entree) => entree.valeur));

const fautes = [];

// 0. LES DEUX EXEMPLAIRES DU REPLI DOIVENT ÊTRE LE MÊME TEXTE. L'application
//    lit celui des ressources, le web celui du paquet ; s'ils divergent, un
//    écran peut partir muet alors que le repli partagé, lui, porte la clé.
if (repliBrut !== readFileSync(REPLI_PARTAGE, 'utf8')) {
  fautes.push(
    `les deux exemplaires du repli français diffèrent : ` +
      `${path.relative(racine, REPLI)} n'est pas ${path.relative(racine, REPLI_PARTAGE)}. ` +
      `C'est celui des ressources que l'application embarque — relancer pnpm i18n:pull, ` +
      `qui écrit les deux depuis la base.`,
  );
}

// 1. LA DÉCLARATION D'ABORD. Un préfixe mort, une exception sans raison : la
//    barrière se vide d'elle-même si on ne regarde pas son propre fichier.
for (const entree of prefixes) {
  if (!entree.prefixe || !entree.pourquoi || !entree.fabriquePar) {
    fautes.push(
      `cles-dynamiques.json : un préfixe sans prefixe, fabriquePar ou pourquoi (${JSON.stringify(entree)})`,
    );
    continue;
  }

  // CHAQUE VALEUR POSSIBLE EST VÉRIFIÉE, pas seulement le préfixe. Un préfixe
  // seul ne garantit rien : « error. » serait satisfait par une unique clé
  // `error.generic` pendant qu'un OL067 ajouté la veille partirait muet. Les
  // valeurs viennent soit d'une liste écrite ici, soit — et c'est le cas des
  // codes d'erreur — des littéraux d'un symbole du code lui-même, pour que la
  // liste ne puisse pas vieillir à côté de lui.
  let valeurs = entree.valeurs ?? [];
  if (entree.valeursDepuis) {
    const { fichier, symbole } = entree.valeursDepuis;
    const source = readFileSync(path.join(racine, fichier), 'utf8');
    const bloc = source.match(new RegExp(`${symbole}[^=]*=\\s*\\[([\\s\\S]*?)\\]`));
    if (!bloc) {
      fautes.push(
        `cles-dynamiques.json : le symbole « ${symbole} » est introuvable dans ${fichier}. ` +
          `Il a été renommé ou supprimé : la déclaration ne surveille plus rien.`,
      );
      continue;
    }
    valeurs = [...bloc[1].matchAll(/"([^"]+)"/g)].map(([, valeur]) => valeur);
  }

  if (valeurs.length === 0) {
    fautes.push(
      `cles-dynamiques.json : le préfixe « ${entree.prefixe} » ne déclare aucune valeur. ` +
        `Un préfixe sans valeurs couvre n'importe quoi.`,
    );
    continue;
  }

  for (const valeur of valeurs) {
    const cle = `${entree.prefixe}${valeur}`;
    if (!(cle in repli)) {
      fautes.push(
        `${entree.fabriquePar} peut fabriquer « ${cle} », qui n'existe pas dans le repli français. ` +
          `Ce refus s'afficherait vide. L'écrire en base puis relancer pnpm i18n:pull.`,
      );
    }
  }
}
for (const entree of declaration.pasDesCles ?? []) {
  if (!entree.valeur || !entree.pourquoi) {
    fautes.push(
      `cles-dynamiques.json : une exception sans valeur ou sans pourquoi (${JSON.stringify(entree)})`,
    );
  }
}

// 2. LE CODE. Les clés citées en clair doivent exister ; les clés fabriquées
//    doivent tomber sous un préfixe déclaré.
let litterales = 0;
let fabriquees = 0;
const generesIgnores = [];

for (const dossier of SOURCES) {
  for (const fichier of fichiersSwift(path.join(racine, dossier))) {
    const source = readFileSync(fichier, 'utf8');
    const relatif = path.relative(racine, fichier);
    if (estGenere(source)) {
      generesIgnores.push(path.basename(fichier));
      continue;
    }

    for (const [, cle] of source.matchAll(FORME_DE_CLE)) {
      if (pasDesCles.has(cle)) continue;
      litterales += 1;
      if (!(cle in repli)) {
        fautes.push(
          `${relatif} : la clé « ${cle} » n'existe pas dans le repli français. ` +
            `L'écran partirait muet en Release. L'écrire en base puis relancer pnpm i18n:pull, ` +
            `ou — si ce n'est pas une clé — la déclarer dans apps/ios/cles-dynamiques.json avec sa raison.`,
        );
      }
    }

    for (const [, debut] of source.matchAll(CLE_FABRIQUEE)) {
      if (!debut.includes('.')) continue;
      fabriquees += 1;
      const couvert = prefixes.some((entree) => debut.startsWith(entree.prefixe));
      if (!couvert) {
        fautes.push(
          `${relatif} : la clé fabriquée « ${debut}… » ne tombe sous aucun préfixe déclaré. ` +
            `L'ajouter à apps/ios/cles-dynamiques.json avec ce qui la fabrique et pourquoi.`,
        );
      }
    }
  }
}

if (fautes.length > 0) {
  console.error('Barrière « clés iOS » : la construction échoue.\n');
  for (const faute of fautes) console.error(`  ✗ ${faute}`);
  console.error(
    `\n${fautes.length} problème(s). Aucun texte de remplacement n'est inventé : une clé manquante s'écrit en base.`,
  );
  process.exit(1);
}

const ignores =
  generesIgnores.length > 0
    ? ` ${generesIgnores.length} fichier(s) généré(s) ignoré(s) : ${generesIgnores.sort().join(', ')}.`
    : ' Aucun fichier généré ignoré.';

console.log(
  `Barrière « clés iOS » : ${litterales} clés citées et ${fabriquees} clés fabriquées, ` +
    `toutes couvertes par le repli embarqué (${Object.keys(repli).length} textes), ` +
    `identique à celui du paquet partagé.${ignores}`,
);
