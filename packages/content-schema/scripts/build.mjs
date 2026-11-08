#!/usr/bin/env node
/**
 * Transforme les schémas JSON en SQL : une fonction IMMUTABLE qui rend le
 * schéma, utilisable dans une contrainte CHECK avec pg_jsonschema.
 *
 * Pourquoi une fonction et non une table : une contrainte CHECK ne peut pas
 * lire une table. Le schéma doit donc vivre dans le code SQL.
 *
 * Changer un schéma = incrémenter sa version et écrire une NOUVELLE migration
 * (une migration appliquée ne se modifie pas). Ce fichier généré est la source
 * à recopier, et la CI vérifie qu'il correspond toujours aux schémas JSON.
 */
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const SCHEMAS = [
  { kind: 'exercise', version: 1, file: 'exercise.v1.json' },
  { kind: 'badge-rule', version: 1, file: 'badge-rule.v1.json' },
  { kind: 'lesson', version: 1, file: 'lesson.v1.json' },
];
const TAG = '$ol_schema$';

const cases = SCHEMAS.map(({ kind, version, file }) => {
  const schema = JSON.parse(readFileSync(join(ROOT, 'schemas', file), 'utf8'));
  const literal = JSON.stringify(schema, null, 2);
  return `    when p_kind = '${kind}' and p_version = ${version} then ${TAG}${literal}${TAG}::jsonb`;
}).join('\n');

const BODY = '$ol_fn$';

const sql = `-- GÉNÉRÉ par : pnpm content-schema:build
-- Source : packages/content-schema/schemas/. Ne pas éditer à la main.
create or replace function public.content_schema(p_kind text, p_version integer)
returns jsonb
language sql
immutable
set search_path = ''
as ${BODY}
  select case
${cases}
    else null
  end
${BODY};

comment on function public.content_schema is
  'Schema JSON d''un type de contenu, pour validation par pg_jsonschema. Genere depuis packages/content-schema.';
`;

mkdirSync(join(ROOT, 'generated'), { recursive: true });
writeFileSync(join(ROOT, 'generated', 'content-schemas.sql'), sql);
console.log(`content-schema : ${SCHEMAS.length} schema(s) -> generated/content-schemas.sql`);
