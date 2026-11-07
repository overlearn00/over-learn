// Génère, depuis tokens.json : CSS (Tailwind v4), TS (pages de preuve), stubs Swift et Kotlin.
// Aucune de ces sorties ne doit être éditée à la main : la CI échoue si elles divergent.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ROOT,
  tokens,
  themeKeys,
  themeOf,
  defaultThemeKey,
  semanticColors,
  semanticThemeless,
  componentRefs,
  semanticVarName,
  componentVarName,
  THEMELESS_GROUPS,
} from './lib.mjs';

const OUT = join(ROOT, 'generated');
mkdirSync(OUT, { recursive: true });

const themeless = semanticThemeless();
const components = componentRefs();
const defaultLight = semanticColors('light', defaultThemeKey);

const HEADER = `/* GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
   Régénérer avec : pnpm tokens:build */`;

/** Attribut qui porte le thème sur <html>. Un seul endroit le nomme. */
const THEME_ATTRIBUTE = 'data-design-theme';

const declarations = (colors, indent) =>
  Object.entries(colors)
    .map(([key, value]) => `${indent}${semanticVarName('color', key)}: ${value};`)
    .join('\n');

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

lines.push(
  `  /* Couleurs du thème par défaut (${defaultThemeKey}). Les autres thèmes les`,
  `     redéclarent plus bas, sous [${THEME_ATTRIBUTE}]. */`,
);
lines.push(declarations(defaultLight, '  '));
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

/**
 * Pour chaque thème : le mode clair sous l'attribut, puis le mode sombre —
 * d'abord à la préférence du système, ensuite forcé par data-theme.
 *
 * L'ordre et la spécificité comptent. Le bloc sombre d'un thème porte DEUX
 * attributs : il gagne donc sur le bloc clair du même thème (un attribut) et
 * sur le bloc sombre de la racine. Écrit dans l'autre ordre, un thème choisi
 * repasserait en clair dès que le système est en sombre.
 *
 * Le sélecteur de thème ne porte PAS `:root`, volontairement : la page de choix
 * doit pouvoir afficher les trois thèmes côte à côte, donc un conteneur
 * quelconque doit pouvoir porter un thème. Un thème n'est que des variables de
 * couleur ; rien n'exige qu'elles vivent sur le document.
 */
function themeBlocks(key, scoped) {
  const light = semanticColors('light', key);
  const dark = semanticColors('dark', key);
  const base = scoped ? `[${THEME_ATTRIBUTE}='${key}']` : ':root';
  const block = [];

  if (scoped) {
    block.push(`  /* Thème « ${themeOf(key).label} » */`);
    block.push(`  ${base} {`);
    block.push(declarations(light, '    '));
    block.push('  }', '');
  }

  block.push('  @media (prefers-color-scheme: dark) {');
  block.push(`    ${base}:not([data-theme='light']) {`);
  block.push(declarations(dark, '      '));
  block.push('    }');
  block.push('  }', '');
  block.push(`  ${base}[data-theme='dark'] {`);
  block.push(declarations(dark, '    '));
  block.push('  }', '');

  return block;
}

lines.push('  /* Thème sombre : seules les couleurs semantic changent. */');
lines.push(...themeBlocks(defaultThemeKey, false));
for (const key of themeKeys) {
  lines.push(...themeBlocks(key, true));
}

lines.push('}', '');

writeFileSync(join(OUT, 'tokens.css'), lines.join('\n'));

// --- TS (consommé par les pages de preuve, pour n'y rien écrire en dur) --
const ts = `${HEADER}
export const tokenMeta = ${JSON.stringify(tokens.meta, null, 2)} as const;

export const themeAttribute = ${JSON.stringify(THEME_ATTRIBUTE)} as const;

export const defaultDesignTheme = ${JSON.stringify(defaultThemeKey)} as const;

/**
 * Les trois thèmes de la design v0, valeurs résolues. La page /dev/themes s'en
 * sert pour afficher les pastilles : aucune couleur n'y est donc écrite à la
 * main, et une palette modifiée dans tokens.json se voit sans toucher au JSX.
 */
export const designThemes = ${JSON.stringify(
  themeKeys.map((key) => ({
    key,
    label: themeOf(key).label,
    note: themeOf(key).$comment ?? '',
    light: semanticColors('light', key),
    dark: semanticColors('dark', key),
  })),
  null,
  2,
)} as const;

export type DesignThemeKey = (typeof designThemes)[number]['key'];

export const semanticColorTokens = ${JSON.stringify(
  Object.keys(defaultLight).map((key) => ({ token: key, cssVar: semanticVarName('color', key) })),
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
// Un enum par thème : iOS et Android devront faire le même choix que le web, et
// l'oubli d'un thème se verrait à la compilation.
const swiftCase = (k) => k.replace(/[.-](\w)/g, (_, c) => c.toUpperCase());
const pascal = (k) => k.charAt(0).toUpperCase() + swiftCase(k).slice(1);

const swiftThemes = themeKeys
  .map((key) => {
    const colors = semanticColors('light', key);
    return `    public enum ${pascal(key)} {
${Object.entries(colors)
  .map(([k, v]) => {
    const [r, g, b] = [1, 3, 5].map((i) => parseInt(v.replace('#', '').slice(i - 1, i + 1), 16));
    return `        public static let ${swiftCase(k)} = Color(.sRGB, red: ${(r / 255).toFixed(4)}, green: ${(g / 255).toFixed(4)}, blue: ${(b / 255).toFixed(4)})`;
  })
  .join('\n')}
    }`;
  })
  .join('\n');

const swift = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
import SwiftUI

public enum OverLearnTheme {
${swiftThemes}
}
`;
writeFileSync(join(OUT, 'Tokens.swift'), swift);

const kotlinThemes = themeKeys
  .map((key) => {
    const colors = semanticColors('light', key);
    return `    object ${pascal(key)} {
${Object.entries(colors)
  .map(([k, v]) => `        val ${swiftCase(k)} = Color(0xFF${v.replace('#', '').toUpperCase()})`)
  .join('\n')}
    }`;
  })
  .join('\n');

const kotlin = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
package fr.overlearn.designtokens

import androidx.compose.ui.graphics.Color

object OverLearnTheme {
${kotlinThemes}
}
`;
writeFileSync(join(OUT, 'Tokens.kt'), kotlin);

console.log(
  `tokens: ${themeKeys.length} thèmes (${themeKeys.join(', ')}), ` +
    `${Object.keys(defaultLight).length} couleurs semantic par thème et par mode, ` +
    `${Object.keys(components).length} tokens de composant ` +
    `-> generated/{tokens.css,tokens.ts,Tokens.swift,Tokens.kt}`,
);
