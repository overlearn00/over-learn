#!/usr/bin/env node
/**
 * BARRIÈRE : l'icône de lancement Android est-elle encore celle de la charte ?
 *
 * Les trois couches de l'icône adaptative vivent à deux endroits :
 *
 *   - `packages/brand/generated/android/` — la source, écrite par
 *     `packages/brand/scripts/build.mjs` depuis la charte v2 d'Aïda ;
 *   - `apps/android/app/src/main/res/drawable/` — la copie, parce que AAPT
 *     ne lit les ressources que sous `res/` et qu'un lien symbolique y est
 *     une fragilité de plus à expliquer.
 *
 * Ce script empêche la seule chose qui compte : qu'une des deux copies change
 * seule. Une couleur corrigée dans la charte et pas dans l'app donnerait une
 * icône périmée sur le téléphone des familles, et PERSONNE NE LE VERRAIT —
 * une icône ne se regarde pas, elle se reconnaît.
 *
 * POURQUOI CETTE BARRIÈRE EXISTE. Le lot du logo a généré ces trois fichiers
 * sans que rien ne les branche dans l'application : le manifeste n'avait pas
 * d'`android:icon`, et l'app se serait installée avec l'icône par défaut
 * d'Android. Le contrôle de l'icône iOS avait été fait octet par octet, celui
 * d'Android oublié. Une barrière vaut mieux qu'une bonne intention.
 */
import { readFileSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';

const SOURCE = 'packages/brand/generated/android';
const COPIE = 'apps/android/app/src/main/res/drawable';
const DESCRIPTEUR = 'apps/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml';
const MANIFESTE = 'apps/android/app/src/main/AndroidManifest.xml';
const COUCHES = ['background', 'foreground', 'monochrome'];

const empreinte = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
const fautes = [];

for (const couche of COUCHES) {
  const nom = `ic_launcher_${couche}.xml`;
  const source = `${SOURCE}/${nom}`;
  const copie = `${COPIE}/${nom}`;
  if (!existsSync(source)) {
    fautes.push(`${source} manque : le paquet brand ne génère plus cette couche.`);
    continue;
  }
  if (!existsSync(copie)) {
    fautes.push(`${copie} manque. Recopie-le depuis ${source}.`);
    continue;
  }
  const a = empreinte(source);
  const b = empreinte(copie);
  if (a !== b) {
    fautes.push(
      `${copie} a dérivé de ${source}.\n` +
        `    source ${a.slice(0, 12)}  copie ${b.slice(0, 12)}\n` +
        `    Recopie la source : l'app ne décide pas de la charte.`,
    );
  }
}

if (!existsSync(DESCRIPTEUR)) {
  fautes.push(`${DESCRIPTEUR} manque : sans lui, les trois couches ne forment pas une icône.`);
} else {
  const d = readFileSync(DESCRIPTEUR, 'utf8');
  for (const couche of COUCHES) {
    if (!d.includes(`@drawable/ic_launcher_${couche}`)) {
      fautes.push(
        `${DESCRIPTEUR} ne référence pas la couche « ${couche} ».` +
          (couche === 'monochrome'
            ? ` Sans elle, Android 13+ garde l'icône en couleur au milieu d'icônes thématisées.`
            : ''),
      );
    }
  }
}

const m = readFileSync(MANIFESTE, 'utf8');
if (!/android:icon\s*=\s*"@mipmap\/ic_launcher"/.test(m)) {
  fautes.push(
    `${MANIFESTE} n'a pas d'\`android:icon="@mipmap/ic_launcher"\`.\n` +
      `    L'application s'installerait avec l'icône par défaut d'Android.`,
  );
}

if (fautes.length > 0) {
  console.error("L'icône de lancement Android ne correspond plus à la charte :\n");
  for (const f of fautes) console.error(`  - ${f}`);
  console.error(
    '\nLa source est `packages/brand/generated/android/`, écrite depuis la charte.\n' +
      'Ne corrige jamais la copie à la main pour faire taire cette barrière.',
  );
  process.exit(1);
}

console.log(
  `Icône de lancement Android : ${COUCHES.length} couches identiques à la charte, ` +
    `descripteur complet, manifeste branché.`,
);
