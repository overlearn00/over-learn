// Résolution des tokens. Partagée par le générateur et le contrôle de contraste.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
export const ROOT = join(here, '..');
export const tokens = JSON.parse(readFileSync(join(ROOT, 'tokens.json'), 'utf8'));

/* --- THÈMES -----------------------------------------------------------------
   Un thème porte SES primitives de couleur et SON remappage semantic. Tout le
   reste des primitives (espaces, typographie, formes) est commun : un thème ne
   peut donc pas déplacer une mise en page, seulement la colorer. */

export const themeKeys = Object.keys(tokens.themes).filter((key) => !key.startsWith('$'));

export const defaultThemeKey = tokens.meta.defaultTheme;

if (!themeKeys.includes(defaultThemeKey)) {
  throw new Error(`meta.defaultTheme (${defaultThemeKey}) ne désigne aucun thème.`);
}

export function themeOf(key) {
  const theme = tokens.themes[key];
  if (!theme) throw new Error(`Thème inconnu : ${key}`);
  return theme;
}

const REF = /^\{([^}]+)\}$/;

/**
 * Résout un chemin de primitive en tenant compte des clés pointées
 * ("color.grey.50"). Les couleurs sont cherchées dans le thème, le reste dans
 * les primitives communes : c'est ce qui garantit qu'un thème ne redéfinit que
 * des couleurs.
 */
function primitiveValue(path, themeKey) {
  const rest = path.slice('primitives.'.length);
  const group = rest.slice(0, rest.indexOf('.'));
  const key = rest.slice(rest.indexOf('.') + 1);

  if (group === 'color') {
    if (!themeKey) {
      throw new Error(`Couleur primitive (${path}) demandée hors d'un thème.`);
    }
    const value = themeOf(themeKey).primitives.color[key];
    if (value === undefined) {
      throw new Error(`Couleur inconnue dans le thème ${themeKey} : ${path}`);
    }
    return value;
  }

  if (tokens.primitives.color !== undefined) {
    throw new Error(
      'primitives.color ne doit plus exister : les couleurs appartiennent aux thèmes.',
    );
  }

  const value = tokens.primitives?.[group]?.[key];
  if (value === undefined) throw new Error(`Primitive inconnue : ${path}`);
  return value;
}

/** Nom de la variable CSS d'un token semantic, par namespace Tailwind quand il existe. */
export function semanticVarName(group, key) {
  const dashed = key.replaceAll('.', '-');
  if (group === 'color') return `--color-${dashed}`;
  if (group === 'space') return `--spacing-${dashed.replace(/^space-/, '')}`;
  if (group === 'typography') {
    if (key.startsWith('font.')) return `--font-${dashed.replace(/^font-/, '')}`;
    if (key.startsWith('text.')) return `--text-${dashed.replace(/^text-/, '')}`;
    if (key.startsWith('leading.')) return `--leading-${dashed.replace(/^leading-/, '')}`;
  }
  if (group === 'shape') {
    if (key.startsWith('radius.')) return `--radius-${dashed.replace(/^radius-/, '')}`;
    return `--ol-${dashed}`;
  }
  return `--ol-${dashed}`;
}

export function componentVarName(key) {
  return `--ol-${key.replaceAll('.', '-')}`;
}

/** Groupes semantic indépendants du thème (tout sauf les couleurs). */
export const THEMELESS_GROUPS = ['typography', 'space', 'shape', 'motion', 'size'];

/**
 * Valeurs littérales des couleurs semantic d'un thème et d'un mode :
 * { "text.primary": "#171510" }.
 *
 * Les trois thèmes doivent exposer EXACTEMENT les mêmes clés. Sans ce contrôle,
 * basculer de thème laisserait une variable non définie, donc un texte
 * invisible — et personne ne le verrait avant la capture d'écran.
 */
export function semanticColors(mode, themeKey = defaultThemeKey) {
  const table = themeOf(themeKey).semantic[mode]?.color;
  if (!table) throw new Error(`Mode inconnu pour le thème ${themeKey} : ${mode}`);

  const reference = Object.keys(themeOf(defaultThemeKey).semantic[mode].color);
  const mine = Object.keys(table);
  const missing = reference.filter((key) => !mine.includes(key));
  const extra = mine.filter((key) => !reference.includes(key));
  if (missing.length > 0 || extra.length > 0) {
    throw new Error(
      `Le thème ${themeKey} (${mode}) ne déclare pas les mêmes tokens que ${defaultThemeKey} : ` +
        `manquants [${missing.join(', ')}], en trop [${extra.join(', ')}]`,
    );
  }

  return Object.fromEntries(
    Object.entries(table).map(([key, raw]) => {
      const match = REF.exec(raw);
      if (!match) return [key, raw];
      const path = match[1];
      if (!path.startsWith('primitives.')) {
        throw new Error(
          `La couche semantic ne peut référencer que des primitives (${key} -> ${path}).`,
        );
      }
      return [key, primitiveValue(path, themeKey)];
    }),
  );
}

/** Valeurs littérales des tokens semantic non colorés, par groupe. */
export function semanticThemeless() {
  const out = {};
  for (const group of THEMELESS_GROUPS) {
    out[group] = {};
    for (const [key, raw] of Object.entries(tokens.semantic[group] ?? {})) {
      if (key.startsWith('$')) continue;
      const match = REF.exec(raw);
      out[group][key] = match ? primitiveValue(match[1]) : raw;
    }
  }
  return out;
}

/**
 * Tokens de composant : on garde une RÉFÉRENCE var(...) et non la valeur,
 * sinon ni le thème sombre ni le changement de thème ne pourraient les faire
 * varier.
 */
export function componentRefs() {
  const out = {};
  for (const [key, raw] of Object.entries(tokens.component)) {
    if (key.startsWith('$')) continue;
    const match = REF.exec(raw);
    if (!match) {
      throw new Error(`Token de composant littéral interdit : ${key} = ${raw}.`);
    }
    const path = match[1];
    if (path.startsWith('primitives.')) {
      throw new Error(
        `${key} pointe vers une primitive. Un composant doit passer par la couche semantic.`,
      );
    }
    if (!path.startsWith('semantic.')) throw new Error(`Référence inconnue : ${path}`);
    const rest = path.slice('semantic.'.length);
    const group = rest.slice(0, rest.indexOf('.'));
    const key2 = rest.slice(rest.indexOf('.') + 1);
    // Les clés de tokens.json sont pointées ("surface.inverse") : lecture directe,
    // jamais par découpage sur le point.
    const table =
      group === 'color' ? themeOf(defaultThemeKey).semantic.light.color : tokens.semantic[group];
    if (table?.[key2] === undefined) {
      throw new Error(`Token semantic inconnu : ${path}`);
    }
    out[key] = `var(${semanticVarName(group, key2)})`;
  }
  return out;
}

// --- Contraste WCAG ---

export function hexToRgb(hex) {
  const h = hex.replace('#', '');
  const full = h.length === 3 ? [...h].map((c) => c + c).join('') : h;
  return [0, 2, 4].map((i) => parseInt(full.slice(i, i + 2), 16));
}

export function relativeLuminance(hex) {
  const [r, g, b] = hexToRgb(hex).map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrastRatio(fg, bg) {
  const l1 = relativeLuminance(fg);
  const l2 = relativeLuminance(bg);
  const [hi, lo] = l1 > l2 ? [l1, l2] : [l2, l1];
  return (hi + 0.05) / (lo + 0.05);
}
