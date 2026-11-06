#!/usr/bin/env node
/**
 * Régénère les types TypeScript depuis le schéma Postgres local.
 * Le schéma est la source de vérité : les types en découlent, jamais l'inverse.
 */
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';

const OUT = 'packages/db/src/database.types.ts';

const generated = execFileSync(
  'supabase',
  ['gen', 'types', 'typescript', '--local', '--schema', 'public'],
  { encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 },
);

const header = `// GÉNÉRÉ par \`pnpm db:types\` depuis le schéma Postgres local.
// Ne pas éditer : le schéma est la source de vérité, les types en découlent.
`;

writeFileSync(OUT, `${header}${generated}`);
console.log(`${OUT} régénéré (${generated.split('\n').length} lignes).`);
