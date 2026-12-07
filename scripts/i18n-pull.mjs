#!/usr/bin/env node
/**
 * Génère packages/i18n/fallback.fr.json depuis la table ui_strings.
 *
 * Pourquoi un fichier généré et non une seconde source : les textes vivent en
 * base pour qu'Aïda les corrige sans déploiement. Mais au premier chargement
 * (et hors-ligne) l'app n'a pas encore la réponse réseau : il lui faut un
 * français embarqué. Ce fichier est donc une PHOTO de la base, jamais édité à
 * la main — la CI échoue s'il diverge.
 *
 * LA PHOTO SE PREND SUR LA RECETTE CLOUD, JAMAIS SUR UNE BASE LOCALE.
 *
 * Ce script lit `NEXT_PUBLIC_SUPABASE_URL`, donc la base que le `.env.local`
 * désigne. Lancé contre une base locale, il embarque dans le repli — et donc
 * dans le paquet iOS — des clés qui n'existent QUE dans `supabase/seed.sql` :
 * on croit alors avoir des textes qu'aucun client n'aura jamais, et rien ne le
 * signale, puisque le fichier est cohérent avec la base qu'on a interrogée.
 *
 * Ce n'est pas une hypothèse : le repli a porté seize clés `foundations.*` et
 * `common.direction` depuis la phase 0 (commit `0c670ef`) sans qu'elles aient
 * jamais existé en Recette. Le pull du 2026-12-07 les a retirées, et c'est la
 * bonne réponse. Avant de lancer ce script, vérifier que l'URL est bien celle
 * du projet cloud.
 *
 * L'EXPORT EST PAGINÉ, et c'est une correction de la phase F.
 *
 * PostgREST borne toute réponse à mille lignes (`db-max-rows`), SANS erreur :
 * la requête réussit, et il manque la fin. Le corpus français a dépassé mille
 * textes en phase F ; l'export s'arrêtait donc à `site.…` et perdait les
 * soixante-quatorze clés de l'espace professeur, silencieusement. Un repli
 * incomplet ne se voit pas en développement (la base répond) mais au PREMIER
 * CHARGEMENT d'un visiteur, qui est le seul moment où ce fichier sert.
 *
 * On lit donc par tranches, avec l'en-tête `Range`, et on VÉRIFIE le total
 * annoncé par `Content-Range` : si les deux ne concordent pas, le script
 * échoue au lieu d'écrire un fichier à moitié plein.
 */
import { writeFileSync } from 'node:fs';
import { loadEnvFiles, requireEnv } from './env.mjs';

loadEnvFiles();

const url = requireEnv('NEXT_PUBLIC_SUPABASE_URL');
const key = requireEnv('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY');
const OUT = 'packages/i18n/fallback.fr.json';

/**
 * LA SECONDE COPIE, pour le paquet Swift.
 *
 * Un paquet Swift ne lit pas hors de son dossier : une ressource doit vivre
 * dans son arborescence, sinon le paquet casse dès qu'on l'extrait du dépôt
 * (et Xcode Cloud n'aime pas ces chemins). On écrit donc le MÊME contenu deux
 * fois, et la dérive des deux fichiers est vérifiée — par la CI contre la base,
 * et hors ligne par `scripts/check-ios-sync.mjs`, qui refuse deux octets de
 * différence. Un fichier généré de plus ne coûte rien ; un paquet qui dépend de
 * l'arborescence du dépôt coûte un jour de débogage.
 */
const OUT_IOS = 'apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/fallback.fr.json';

/** Sous la borne de PostgREST, pour que chaque tranche soit rendue entière. */
const PAGE = 500;

const rows = [];
let total = null;
let offset = 0;

for (;;) {
  const response = await fetch(
    `${url}/rest/v1/ui_strings?lang=eq.fr&select=key,value&order=key.asc`,
    {
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`,
        Range: `${offset}-${offset + PAGE - 1}`,
        'Range-Unit': 'items',
        // Fait répondre `Content-Range: 0-499/1044` : le total est ce qui
        // permet de dire « il m'en manque », au lieu de s'arrêter content.
        Prefer: 'count=exact',
      },
    },
  );

  if (!response.ok && response.status !== 206) {
    console.error(
      `Lecture de ui_strings impossible (${response.status}) : ${await response.text()}`,
    );
    process.exit(1);
  }

  const page = await response.json();
  if (!Array.isArray(page)) {
    console.error('Réponse inattendue : un tableau de lignes était attendu.');
    process.exit(1);
  }

  const range = response.headers.get('content-range');
  const announced = Number(range?.split('/')?.[1] ?? Number.NaN);
  if (Number.isFinite(announced)) total = announced;

  rows.push(...page);
  offset += page.length;

  if (page.length === 0 || (total !== null && rows.length >= total)) break;
}

if (rows.length === 0) {
  console.error('ui_strings est vide : lancer `pnpm db:reset` pour appliquer le seed.');
  process.exit(1);
}

if (total !== null && rows.length !== total) {
  console.error(
    `Export incomplet : ${rows.length} textes lus sur ${total} annoncés par la base. ` +
      'Un repli incomplet afficherait des clés brutes au premier chargement.',
  );
  process.exit(1);
}

const strings = Object.fromEntries(rows.map(({ key: k, value }) => [k, value]));

if (Object.keys(strings).length !== rows.length) {
  console.error('Deux lignes portent la même clé : la base ne devrait pas le permettre.');
  process.exit(1);
}

const json = `${JSON.stringify(strings, null, 2)}\n`;
writeFileSync(OUT, json);
writeFileSync(OUT_IOS, json);
console.log(`${OUT} et ${OUT_IOS} : ${rows.length} textes français exportés depuis la base.`);
