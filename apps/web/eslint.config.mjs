import { base } from '@over-learn/config/eslint.base.js';

export default [
  ...base,
  {
    files: ['e2e/**/*.ts', 'playwright.config.ts'],
    // Les tests lisent les clés de la pile locale : ils ne sont pas livrés au
    // navigateur, et la règle « process.env seulement dans lib/env.ts » vise
    // exactement ce risque-là.
    rules: { 'no-restricted-syntax': 'off' },
  },
  {
    files: ['lib/env.ts'],
    // Point d'entrée unique des variables d'environnement.
    rules: { 'no-restricted-syntax': 'off' },
  },
];
