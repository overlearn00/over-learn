#!/usr/bin/env node
/**
 * Le schéma JSON appliqué PAR LA BASE doit être exactement celui de
 * packages/content-schema.
 *
 * Pourquoi ce contrôle en plus de la dérive du fichier généré : la fonction
 * SQL `content_schema` est une COPIE du fichier généré, recopiée dans une
 * migration. Une migration ne se modifie pas après coup ; rien n'empêche donc
 * le JSON source d'évoluer sans qu'une nouvelle migration suive. Ce script
 * compare ce que Postgres applique réellement au contenu du dépôt.
 */
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const DB_URL =
  process.env.SUPABASE_DB_URL ?? 'postgresql://postgres:postgres@127.0.0.1:54322/postgres';

const SCHEMAS = [
  { kind: 'exercise', version: 1, file: 'packages/content-schema/schemas/exercise.v1.json' },
  { kind: 'badge-rule', version: 1, file: 'packages/content-schema/schemas/badge-rule.v1.json' },
  { kind: 'lesson', version: 1, file: 'packages/content-schema/schemas/lesson.v1.json' },
];

/** Comparaison indépendante de l'ordre des clés et de la mise en forme. */
function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') {
    return Object.fromEntries(
      Object.keys(value)
        .sort()
        .map((key) => [key, canonical(value[key])]),
    );
  }
  return value;
}

let failures = 0;

for (const { kind, version, file } of SCHEMAS) {
  const expected = JSON.parse(readFileSync(file, 'utf8'));

  const raw = execFileSync(
    'psql',
    [DB_URL, '-At', '-c', `select public.content_schema('${kind}', ${version})`],
    { encoding: 'utf8' },
  ).trim();

  if (!raw) {
    console.error(`${kind} v${version} : la base ne connaît pas ce schéma.`);
    failures += 1;
    continue;
  }

  const inDatabase = JSON.parse(raw);
  const a = JSON.stringify(canonical(expected));
  const b = JSON.stringify(canonical(inDatabase));

  if (a !== b) {
    console.error(`${kind} v${version} : le schéma appliqué par la base diffère de ${file}.`);
    console.error('  Écrire une NOUVELLE migration avec le schéma régénéré, en incrémentant la');
    console.error('  version si la forme du contenu change.');
    failures += 1;
  } else {
    console.log(`${kind} v${version} : la base applique bien le schéma du dépôt.`);
  }
}

if (failures > 0) process.exit(1);
