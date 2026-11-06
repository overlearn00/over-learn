// Config ESLint partagée. Elle porte deux des règles non négociables :
//  - aucun texte d'interface dans le code (react/jsx-no-literals) ;
//  - aucune couleur / taille en dur dans les littéraux (no-restricted-syntax).
// Le reste des barrières vit dans scripts/check-no-hardcoded.mjs, parce qu'un
// scan de fichier attrape aussi le CSS, que ESLint ne lit pas.
import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import react from 'eslint-plugin-react';

/** Couleurs hexadécimales, rgb()/hsl(), et tailles en px écrites à la main. */
const HARDCODED_STYLE = String.raw`#[0-9a-fA-F]{3,8}\b|\b(rgb|rgba|hsl|hsla)\(|\b\d+(\.\d+)?px\b`;

export const base = tseslint.config(
  { ignores: ['**/.next/**', '**/dist/**', '**/generated/**', '**/node_modules/**'] },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ['**/*.{ts,tsx}'],
    plugins: { react },
    languageOptions: {
      parserOptions: { ecmaFeatures: { jsx: true } },
    },
    rules: {
      // Règle 1 : rien en dur, textes.
      'react/jsx-no-literals': [
        'error',
        { noStrings: true, allowedStrings: [], ignoreProps: true, noAttributeStrings: false },
      ],
      // Règle 2 : rien en dur, style.
      'no-restricted-syntax': [
        'error',
        {
          selector: `Literal[value=/${HARDCODED_STYLE}/]`,
          message:
            'Couleur ou taille en dur. Passer par un token de packages/design-tokens (variable CSS ou classe Tailwind générée).',
        },
        {
          selector: `TemplateElement[value.raw=/${HARDCODED_STYLE}/]`,
          message:
            'Couleur ou taille en dur. Passer par un token de packages/design-tokens (variable CSS ou classe Tailwind générée).',
        },
        {
          selector: "MemberExpression[object.name='process'][property.name='env']",
          message:
            'Lire process.env seulement dans lib/env.ts, qui valide les variables et garde la clé service_role côté serveur.',
        },
      ],
      '@typescript-eslint/no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
      '@typescript-eslint/consistent-type-imports': 'error',
    },
  },
);

export default base;
