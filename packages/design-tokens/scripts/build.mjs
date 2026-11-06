// Génère, depuis tokens.json : CSS (Tailwind v4), TS (page de preuve), stubs Swift et Kotlin.
// Aucune de ces sorties ne doit être éditée à la main : la CI échoue si elles divergent.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ROOT,
  tokens,
  semanticColors,
  semanticThemeless,
  componentRefs,
  semanticVarName,
  componentVarName,
  THEMELESS_GROUPS,
} from './lib.mjs';

const OUT = join(ROOT, 'generated');
mkdirSync(OUT, { recursive: true });

const light = semanticColors('light');
const dark = semanticColors('dark');
const themeless = semanticThemeless();
const components = componentRefs();

const HEADER = `/* GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
   Régénérer avec : pnpm tokens:build */`;

// --- CSS ---------------------------------------------------------------
const lines = [HEADER, '', '@theme {'];

// On REMET À ZÉRO les namespaces Tailwind avant de déclarer les nôtres :
// sans ça, `bg-blue-500` ou `p-96` resteraient disponibles et contourneraient les tokens.
lines.push(
  '  /* La palette et les échelles Tailwind par défaut sont supprimées :',
  "     seuls les tokens Over'Learn doivent exister. */",
  '  --color-*: initial;',
  '  --spacing-*: initial;',
  '  --text-*: initial;',
  '  --font-*: initial;',
  '  --leading-*: initial;',
  '  --radius-*: initial;',
  '',
);

for (const [key, value] of Object.entries(light)) {
  lines.push(`  ${semanticVarName('color', key)}: ${value};`);
}
lines.push('');
for (const group of THEMELESS_GROUPS) {
  for (const [key, value] of Object.entries(themeless[group])) {
    lines.push(`  ${semanticVarName(group, key)}: ${value};`);
  }
}
lines.push('}', '');

lines.push('@layer base {');
lines.push('  :root {');
lines.push(
  "    /* Taille de texte réglable : un seul point d'entrée, utilisé par html{font-size} */",
);
lines.push('    --ol-text-scale: 1;');
for (const [key, value] of Object.entries(components)) {
  lines.push(`    ${componentVarName(key)}: ${value};`);
}
lines.push('  }', '');

const darkDecls = Object.entries(dark)
  .map(([key, value]) => `    ${semanticVarName('color', key)}: ${value};`)
  .join('\n');

lines.push('  /* Thème sombre : seules les couleurs semantic changent. */');
lines.push('  @media (prefers-color-scheme: dark) {');
lines.push("    :root:not([data-theme='light']) {");
lines.push(darkDecls.replace(/^ {4}/gm, '      '));
lines.push('    }');
lines.push('  }', '');
lines.push("  :root[data-theme='dark'] {");
lines.push(darkDecls);
lines.push('  }');
lines.push('}', '');

writeFileSync(join(OUT, 'tokens.css'), lines.join('\n'));

// --- TS (consommé par la page de preuve, pour n'y rien écrire en dur) --
const ts = `${HEADER}
export const tokenMeta = ${JSON.stringify(tokens.meta, null, 2)} as const;

export const semanticColorTokens = ${JSON.stringify(
  Object.keys(light).map((key) => ({ token: key, cssVar: semanticVarName('color', key) })),
  null,
  2,
)} as const;

export const themelessTokens = ${JSON.stringify(
  THEMELESS_GROUPS.flatMap((group) =>
    Object.entries(themeless[group]).map(([key, value]) => ({
      group,
      token: key,
      cssVar: semanticVarName(group, key),
      value,
    })),
  ),
  null,
  2,
)} as const;

export const componentTokens = ${JSON.stringify(
  Object.keys(components).map((key) => ({ token: key, cssVar: componentVarName(key) })),
  null,
  2,
)} as const;
`;
writeFileSync(join(OUT, 'tokens.ts'), ts);

// --- Stubs natifs : générés dès maintenant pour que l'export casse ici, pas dans 6 mois ---
const swiftCase = (k) => k.replace(/[.-](\w)/g, (_, c) => c.toUpperCase());
const swift = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
import SwiftUI

public enum OverLearnColor {
${Object.entries(light)
  .map(([k, v]) => {
    const [r, g, b] = [1, 3, 5].map((i) => parseInt(v.replace('#', '').slice(i - 1, i + 1), 16));
    return `    public static let ${swiftCase(k)} = Color(.sRGB, red: ${(r / 255).toFixed(4)}, green: ${(g / 255).toFixed(4)}, blue: ${(b / 255).toFixed(4)})`;
  })
  .join('\n')}
}
`;
writeFileSync(join(OUT, 'Tokens.swift'), swift);

const kotlin = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
package fr.overlearn.designtokens

import androidx.compose.ui.graphics.Color

object OverLearnColor {
${Object.entries(light)
  .map(([k, v]) => `    val ${swiftCase(k)} = Color(0xFF${v.replace('#', '').toUpperCase()})`)
  .join('\n')}
}
`;
writeFileSync(join(OUT, 'Tokens.kt'), kotlin);

console.log(
  `tokens: ${Object.keys(light).length} couleurs semantic, ${Object.keys(components).length} tokens de composant -> generated/{tokens.css,tokens.ts,Tokens.swift,Tokens.kt}`,
);
