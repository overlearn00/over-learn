// Résolution des tokens. Partagée par le générateur et le contrôle de contraste.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
export const ROOT = join(here, '..');
export const tokens = JSON.parse(readFileSync(join(ROOT, 'tokens.json'), 'utf8'));

const REF = /^\{([^}]+)\}$/;

/** Résout un chemin de primitive en tenant compte des clés pointées ("color.grey.50"). */
function primitiveValue(path) {
  const rest = path.slice('primitives.'.length);
  const group = rest.slice(0, rest.indexOf('.'));
  const key = rest.slice(rest.indexOf('.') + 1);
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

/** Valeurs littérales des couleurs semantic d'un thème : { "text.primary": "#1B1815" }. */
export function semanticColors(theme) {
  const entries = Object.entries(tokens.semantic[theme].color);
  return Object.fromEntries(
    entries.map(([key, raw]) => {
      const match = REF.exec(raw);
      if (!match) return [key, raw];
      const path = match[1];
      if (!path.startsWith('primitives.')) {
        throw new Error(
          `La couche semantic ne peut référencer que des primitives (${key} -> ${path}).`,
        );
      }
      return [key, primitiveValue(path)];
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
 * sinon le thème sombre ne pourrait pas les faire varier.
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
    const table = group === 'color' ? tokens.semantic.light.color : tokens.semantic[group];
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
