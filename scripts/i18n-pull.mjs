#!/usr/bin/env node
/**
 * Génère packages/i18n/fallback.fr.json depuis la table ui_strings.
 *
 * Pourquoi un fichier généré et non une seconde source : les textes vivent en
 * base pour qu'Aïda les corrige sans déploiement. Mais au premier chargement
 * (et hors-ligne) l'app n'a pas encore la réponse réseau : il lui faut un
 * français embarqué. Ce fichier est donc une PHOTO de la base, jamais édité à
 * la main — la CI échoue s'il diverge.
 */
import { writeFileSync } from 'node:fs';
import { loadEnvFiles, requireEnv } from './env.mjs';

loadEnvFiles();

const url = requireEnv('NEXT_PUBLIC_SUPABASE_URL');
const key = requireEnv('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY');
const OUT = 'packages/i18n/fallback.fr.json';

const response = await fetch(
  `${url}/rest/v1/ui_strings?lang=eq.fr&select=key,value&order=key.asc`,
  { headers: { apikey: key, Authorization: `Bearer ${key}` } },
);

if (!response.ok) {
  console.error(`Lecture de ui_strings impossible (${response.status}) : ${await response.text()}`);
  process.exit(1);
}

const rows = await response.json();
if (!Array.isArray(rows) || rows.length === 0) {
  console.error('ui_strings est vide : lancer `pnpm db:reset` pour appliquer le seed.');
  process.exit(1);
}

const strings = Object.fromEntries(rows.map(({ key: k, value }) => [k, value]));
writeFileSync(OUT, `${JSON.stringify(strings, null, 2)}\n`);
console.log(`${OUT} : ${rows.length} textes français exportés depuis la base.`);
