#!/usr/bin/env node
/**
 * BARRIÈRE « LES DEUX LIENS D'ANDROID SONT TOUJOURS DES LIENS ».
 *
 * `Tokens.kt` et `fallback.fr.json` sont atteints par LIEN SYMBOLIQUE depuis
 * `apps/android` (ADR 0067) : une seule copie dans le dépôt, donc aucune dérive
 * possible entre le web, iOS et Android.
 *
 * Ce que cette barrière attrape : quelqu'un — un humain pressé, un outil, un
 * `git checkout` sur une machine qui ne gère pas les liens — remplace le lien
 * par une COPIE. Rien ne casse ce jour-là : l'application compile, les tests
 * passent, les couleurs sont les bonnes. La dérive n'apparaît qu'à la
 * régénération suivante, des semaines plus tard, sous la forme d'un écran
 * Android qui n'a pas la couleur du site — et personne ne pense alors à un
 * fichier devenu une copie.
 *
 * Pourquoi iOS, lui, a bien deux COPIES de `fallback.fr.json` : un paquet Swift
 * ne lit pas hors de son dossier. Android n'a pas cette contrainte — AAPT suit
 * le lien et empaquette le contenu (vérifié : 80 431 octets dans l'APK de A1).
 * D'où un lien d'un côté, une copie générée et contrôlée de l'autre.
 */
import { lstatSync, readlinkSync, realpathSync, existsSync } from 'node:fs';
import { resolve, dirname, relative } from 'node:path';

const ROOT = process.cwd();

const LIENS = [
  {
    lien: 'apps/android/app/src/main/kotlin/fr/overlearn/app/tokens/Tokens.kt',
    cible: 'packages/design-tokens/generated/Tokens.kt',
    regenere: 'pnpm tokens:build',
  },
  {
    lien: 'apps/android/app/src/main/assets/fallback.fr.json',
    cible: 'packages/i18n/fallback.fr.json',
    regenere: 'pnpm i18n:pull',
  },
];

const echecs = [];

for (const { lien, cible, regenere } of LIENS) {
  const chemin = resolve(ROOT, lien);
  if (!existsSync(chemin)) {
    echecs.push(
      `${lien} : absent. Le recréer :\n      ln -sfn <chemin relatif vers ${cible}> ${lien}`,
    );
    continue;
  }
  if (!lstatSync(chemin).isSymbolicLink()) {
    echecs.push(
      `${lien} : ce n'est plus un lien symbolique mais un fichier.\n` +
        `      Une copie dérive de sa source sans que rien ne le dise. Le remplacer par un lien\n` +
        `      vers ${cible} (régénéré par « ${regenere} »).`,
    );
    continue;
  }
  const vise = realpathSync(chemin);
  const attendu = realpathSync(resolve(ROOT, cible));
  if (vise !== attendu) {
    echecs.push(
      `${lien} : pointe sur ${relative(ROOT, vise)} au lieu de ${cible}.\n` +
        `      Cible écrite dans le lien : ${readlinkSync(chemin)}\n` +
        `      (depuis ${relative(ROOT, dirname(chemin))})`,
    );
  }
}

if (echecs.length > 0) {
  console.error(`Barrière « liens d'Android » : ${echecs.length} problème(s).\n`);
  for (const e of echecs) console.error(`  ${e}`);
  console.error('\nLa décision est dans docs/adr/0067-organisation-du-depot-pour-android.md.');
  process.exit(1);
}

console.log(`Barrière « liens d'Android » : ${LIENS.length} liens, tous en place.`);
