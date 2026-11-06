import { base } from '@over-learn/config/eslint.base.js';

export default [
  ...base,
  {
    files: ['src/clients.ts'],
    // Ce fichier EST le point d'entrée des variables d'environnement : il a le
    // droit de lire process.env, personne d'autre.
    rules: { 'no-restricted-syntax': 'off' },
  },
];
