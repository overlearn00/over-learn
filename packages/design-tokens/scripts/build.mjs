// Génère, depuis tokens.json : CSS (Tailwind v4), TS (pages de preuve), stubs Swift et Kotlin.
// Aucune de ces sorties ne doit être éditée à la main : la CI échoue si elles divergent.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ROOT,
  tokens,
  MODES,
  semanticColors,
  semanticModeless,
  componentRefs,
  semanticVarName,
  componentVarName,
  parseColor,
  toHex8,
  MODELESS_GROUPS,
} from './lib.mjs';

const OUT = join(ROOT, 'generated');
mkdirSync(OUT, { recursive: true });

const modeless = semanticModeless();
const components = componentRefs();
const light = semanticColors('light');
const dark = semanticColors('dark');

const HEADER = `/* GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.
   Régénérer avec : pnpm tokens:build */`;

const declarations = (colors, indent) =>
  Object.entries(colors)
    .map(([key, value]) => `${indent}${semanticVarName('color', key)}: ${value};`)
    .join('\n');

// --- CSS ---------------------------------------------------------------
// `@theme static` et non `@theme` : sans `static`, Tailwind n'émet QUE les
// variables qu'il voit utilisées par une classe utilitaire. Les tokens lus
// uniquement par du CSS écrit à la main ou par un attribut de composant — les
// huit teints de l'avatar, par exemple — disparaissaient alors du CSS servi, et
// la forme tombait en noir. Un token déclaré doit exister à l'exécution ; c'est
// toute la promesse de ce fichier.
const lines = [HEADER, '', '@theme static {'];

// On REMET À ZÉRO les namespaces Tailwind avant de déclarer les nôtres :
// sans ça, `bg-blue-500` ou `p-96` resteraient disponibles et contourneraient les tokens.
lines.push(
  '  /* La palette et les échelles Tailwind par défaut sont supprimées :',
  "     seuls les tokens Over'learn doivent exister. */",
  '  --color-*: initial;',
  '  --spacing-*: initial;',
  '  --text-*: initial;',
  '  --font-*: initial;',
  '  --leading-*: initial;',
  '  --radius-*: initial;',
  '  --shadow-*: initial;',
  // Les points de rupture de Tailwind (sm 640, md 768, …) sont remplacés par
  // les quatre largeurs du plan : `sm:` ne doit pas exister, sinon une classe
  // responsive viserait une largeur qui n'est pas une largeur de référence.
  '  --breakpoint-*: initial;',
  '',
);

lines.push('  /* Couleurs de la charte, mode clair. Le mode sombre les redéclare plus bas. */');
lines.push(declarations(light, '  '));
lines.push('');
for (const group of MODELESS_GROUPS) {
  for (const [key, value] of Object.entries(modeless[group])) {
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
 * Mode sombre : d'abord la préférence du système, ensuite forcé par
 * `data-theme`. Dans tous les cas, SEULES les couleurs semantic changent — ni
 * une taille, ni un espacement, ni une forme. Un mode sombre qui déplace la
 * mise en page n'est pas un mode, c'est une autre maquette.
 *
 * `:root:not([data-theme='light'])` et non `:root` : un parent qui a forcé le
 * mode clair doit le garder même si son système passe en sombre.
 *
 * LES DEUX BLOCS FORCÉS VISENT `[data-theme=…]` SANS `:root`, et c'est
 * volontaire. Posé sur `<html>`, le sélecteur fait exactement la même chose —
 * mais sans `:root`, il marche aussi sur un élément quelconque, donc une page
 * peut montrer les deux modes CÔTE À CÔTE. C'est ce que fait `/dev/couleurs`,
 * où Aïda compare le clair et le sombre sans changer le réglage de sa machine.
 *
 * Et le bloc « clair forcé » existe désormais en entier, au lieu de reposer
 * seulement sur le `:not()` de la media query : ce `:not()` ne sait neutraliser
 * la préférence système qu'à la racine. Un aperçu clair imbriqué dans une page
 * dont le système est sombre héritait, lui, des variables sombres.
 */
lines.push('  /* Mode sombre : seules les couleurs semantic changent. */');
lines.push('  @media (prefers-color-scheme: dark) {');
lines.push("    :root:not([data-theme='light']) {");
lines.push(declarations(dark, '      '));
lines.push('    }');
lines.push('  }', '');
lines.push("  [data-theme='light'] {");
lines.push(declarations(light, '    '));
lines.push('  }', '');
lines.push("  [data-theme='dark'] {");
lines.push(declarations(dark, '    '));
lines.push('  }', '');

lines.push('}', '');

writeFileSync(join(OUT, 'tokens.css'), lines.join('\n'));

// --- TS (consommé par les pages de preuve, pour n'y rien écrire en dur) --
const ts = `${HEADER}
export const tokenMeta = ${JSON.stringify(tokens.meta, null, 2)} as const;

/**
 * Les deux modes de la charte, valeurs résolues. La page de preuve s'en sert
 * pour afficher les pastilles : aucune couleur n'y est donc écrite à la main,
 * et une valeur modifiée dans tokens.json se voit sans toucher au JSX.
 */
export const paletteModes = ${JSON.stringify(
  MODES.map((mode) => ({ mode, colors: semanticColors(mode) })),
  null,
  2,
)} as const;

export type PaletteMode = (typeof paletteModes)[number]['mode'];

export const semanticColorTokens = ${JSON.stringify(
  Object.keys(light).map((key) => ({ token: key, cssVar: semanticVarName('color', key) })),
  null,
  2,
)} as const;

export const modelessTokens = ${JSON.stringify(
  MODELESS_GROUPS.flatMap((group) =>
    Object.entries(modeless[group]).map(([key, value]) => ({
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

/**
 * Les huit teints de peau de l'avatar, dans l'ordre de la charte. Numérotés, et
 * jamais nommés par une référence ethnique : c'est une décision de la charte,
 * pas une précaution de langage.
 */
export const avatarSkinTokens = ${JSON.stringify(
  Object.keys(light)
    .filter((key) => key.startsWith('avatar.skin.'))
    .map((key) => ({
      token: key,
      number: Number(key.slice('avatar.skin.'.length)),
      cssVar: semanticVarName('color', key),
    })),
  null,
  2,
)} as const;

/** Palettes vestimentaires de la charte : trois couleurs par style. */
export const avatarOutfitPalettes = ${JSON.stringify(
  [
    ...new Set(
      Object.keys(light)
        .filter((key) => key.startsWith('avatar.outfit.'))
        .map((key) => key.split('.')[2]),
    ),
  ].map((style) => ({
    style,
    cssVars: [1, 2, 3].map((n) => semanticVarName('color', 'avatar.outfit.' + style + '.' + n)),
  })),
  null,
  2,
)} as const;
`;
writeFileSync(join(OUT, 'tokens.ts'), ts);

// --- Stubs natifs : générés dès maintenant pour que l'export casse ici, pas dans 6 mois ---
const swiftCase = (k) => k.replace(/[.-](\w)/g, (_, c) => c.toUpperCase());
const pascal = (k) => k.charAt(0).toUpperCase() + swiftCase(k).slice(1);

const swiftColor = (value) => {
  const { r, g, b, a } = parseColor(value);
  const n = (v) => (v / 255).toFixed(4);
  return `Color(.sRGB, red: ${n(r)}, green: ${n(g)}, blue: ${n(b)}, opacity: ${a.toFixed(4)})`;
};

const swiftModes = MODES.map((mode) => {
  const colors = semanticColors(mode);
  return `    public enum ${pascal(mode)} {
${Object.entries(colors)
  .map(([k, v]) => `        public static let ${swiftCase(k)} = ${swiftColor(v)}`)
  .join('\n')}
    }`;
}).join('\n');

const swift = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
import SwiftUI

public enum OverLearnTheme {
${swiftModes}
}
`;
writeFileSync(join(OUT, 'Tokens.swift'), swift);

const kotlinColor = (value) => {
  const hex = toHex8(value);
  // Compose attend AARRGGBB. Sans alpha dans le token, l'opacité est pleine.
  const argb = hex.length === 8 ? hex.slice(6, 8) + hex.slice(0, 6) : `FF${hex}`;
  return `Color(0x${argb})`;
};

const kotlinModes = MODES.map((mode) => {
  const colors = semanticColors(mode);
  return `    object ${pascal(mode)} {
${Object.entries(colors)
  .map(([k, v]) => `        val ${swiftCase(k)} = ${kotlinColor(v)}`)
  .join('\n')}
    }`;
}).join('\n');

const kotlin = `// GÉNÉRÉ depuis tokens.json — ne pas éditer.
package fr.overlearn.designtokens

import androidx.compose.ui.graphics.Color

object OverLearnTheme {
${kotlinModes}
}
`;
writeFileSync(join(OUT, 'Tokens.kt'), kotlin);

console.log(
  `tokens: palette « ${tokens.meta.name} », ` +
    `${Object.keys(light).length} couleurs semantic par mode (${MODES.join(', ')}), ` +
    `${Object.keys(components).length} tokens de composant ` +
    `-> generated/{tokens.css,tokens.ts,Tokens.swift,Tokens.kt}`,
);
