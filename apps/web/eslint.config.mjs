import { base } from '@over-learn/config/eslint.base.js';

export default [
  ...base,
  {
    files: [
      'e2e/**/*.ts',
      'e2e-fumee/**/*.ts',
      'playwright.config.ts',
      'playwright.fumee.config.ts',
    ],
    // Les tests lisent les clés de la pile locale : ils ne sont pas livrés au
    // navigateur, et la règle « process.env seulement dans lib/env.ts » vise
    // exactement ce risque-là.
    //
    // `e2e-fumee` lit trois variables, et AUCUNE clé Supabase : l'adresse du
    // site en ligne et les identifiants de la famille de test jetable. Le test
    // de fumée n'a pas de client administrateur, donc jamais de `service_role`.
    rules: { 'no-restricted-syntax': 'off' },
  },
  {
    files: ['lib/env.ts'],
    // Point d'entrée unique des variables d'environnement.
    rules: { 'no-restricted-syntax': 'off' },
  },
];
