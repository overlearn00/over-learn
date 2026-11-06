import { base } from '@over-learn/config/eslint.base.js';

export default [
  ...base,
  {
    files: ['lib/env.ts'],
    // Point d'entrée unique des variables d'environnement.
    rules: { 'no-restricted-syntax': 'off' },
  },
];
