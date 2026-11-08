// Résolution des tokens. Partagée par le générateur et le contrôle de contraste.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
export const ROOT = join(here, '..');
export const tokens = JSON.parse(readFileSync(join(ROOT, 'tokens.json'), 'utf8'));

/* --- UNE SEULE PALETTE -------------------------------------------------------
   La design v0 faisait coexister trois thèmes le temps d'un choix. Ce choix est
   fait : la charte graphique v2 d'Aïda est la palette, et il n'y a plus de
   thème à sélectionner. Restent les deux MODES, clair et sombre, qui ne sont
   pas un choix de direction mais une préférence système.

   Les trois couches, elles, ne changent pas : primitives -> semantic ->
   component. */

export const MODES = ['light', 'dark'];

const REF = /^\{([^}]+)\}$/;

/** Résout un chemin de primitive, clés pointées comprises ("color.skin.1"). */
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
  // Deux namespaces Tailwind de plus : `--shadow-*` alimente les utilitaires
  // d'ombre, et `--breakpoint-*` les variantes responsives (`lg:`) ET la
  // fonction `theme()` que le CSS écrit à la main emploie dans ses media
  // queries. Sans ce nommage, les points de rupture seraient des variables
  // comme les autres — inutilisables dans une media query.
  if (group === 'shadow') return `--shadow-${dashed.replace(/^shadow-/, '')}`;
  if (group === 'breakpoint') return `--breakpoint-${dashed.replace(/^breakpoint-/, '')}`;
  if (group === 'shape') {
    if (key.startsWith('radius.')) return `--radius-${dashed.replace(/^radius-/, '')}`;
    return `--ol-${dashed}`;
  }
  return `--ol-${dashed}`;
}

export function componentVarName(key) {
  return `--ol-${key.replaceAll('.', '-')}`;
}

/** Groupes semantic qui ne dépendent pas du mode (tout sauf les couleurs). */
export const MODELESS_GROUPS = [
  'typography',
  'space',
  'shape',
  'motion',
  'size',
  'shadow',
  'breakpoint',
];

/**
 * Valeurs littérales des couleurs semantic d'un mode :
 * { "text.primary": "#232049" }.
 *
 * Les deux modes doivent exposer EXACTEMENT les mêmes clés. Sans ce contrôle,
 * passer en sombre laisserait une variable non définie, donc un texte
 * invisible — et personne ne le verrait avant la capture d'écran.
 */
export function semanticColors(mode) {
  const table = tokens.semantic.color[mode];
  if (!table) throw new Error(`Mode de couleur inconnu : ${mode}`);

  const reference = Object.keys(tokens.semantic.color.light).filter((k) => !k.startsWith('$'));
  const mine = Object.keys(table).filter((k) => !k.startsWith('$'));
  const missing = reference.filter((key) => !mine.includes(key));
  const extra = mine.filter((key) => !reference.includes(key));
  if (missing.length > 0 || extra.length > 0) {
    throw new Error(
      `Le mode ${mode} ne déclare pas les mêmes tokens que light : ` +
        `manquants [${missing.join(', ')}], en trop [${extra.join(', ')}]`,
    );
  }

  return Object.fromEntries(
    mine.map((key) => {
      const raw = table[key];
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
export function semanticModeless() {
  const out = {};
  for (const group of MODELESS_GROUPS) {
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
 * sinon le mode sombre ne pourrait pas les faire varier.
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
    const table = group === 'color' ? tokens.semantic.color.light : tokens.semantic[group];
    if (table?.[key2] === undefined) {
      throw new Error(`Token semantic inconnu : ${path}`);
    }
    out[key] = `var(${semanticVarName(group, key2)})`;
  }
  return out;
}

// --- Couleurs : lecture, composition, contraste WCAG ---

/**
 * Accepte `#rgb`, `#rrggbb` et `rgba(r, g, b, a)`. L'alpha compte : la ligne de
 * séparation de la charte est VOLONTAIREMENT translucide
 * (`rgba(35,32,73,.12)`), pour se poser aussi bien sur le papier chaud que sur
 * une carte blanche. L'écrire en opaque obligerait à deux tokens de bordure et
 * l'un des deux serait faux.
 */
export function parseColor(value) {
  const rgba = /^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)\s*(?:,\s*([\d.]+)\s*)?\)$/.exec(
    String(value).trim(),
  );
  if (rgba) {
    return {
      r: Number(rgba[1]),
      g: Number(rgba[2]),
      b: Number(rgba[3]),
      a: rgba[4] === undefined ? 1 : Number(rgba[4]),
    };
  }

  const hex = String(value).trim().replace('#', '');
  if (!/^[0-9a-fA-F]{3,8}$/.test(hex)) throw new Error(`Couleur illisible : ${value}`);
  const full = hex.length === 3 || hex.length === 4 ? [...hex].map((c) => c + c).join('') : hex;
  const [r, g, b] = [0, 2, 4].map((i) => parseInt(full.slice(i, i + 2), 16));
  const a = full.length === 8 ? parseInt(full.slice(6, 8), 16) / 255 : 1;
  return { r, g, b, a };
}

/** Composite une couleur translucide sur un fond opaque. */
export function flatten(value, over = '#FFFFFF') {
  const top = parseColor(value);
  if (top.a >= 1) return top;
  const base = parseColor(over);
  return {
    r: top.r * top.a + base.r * (1 - top.a),
    g: top.g * top.a + base.g * (1 - top.a),
    b: top.b * top.a + base.b * (1 - top.a),
    a: 1,
  };
}

export function relativeLuminance(value, over = '#FFFFFF') {
  const { r, g, b } = flatten(value, over);
  const [lr, lg, lb] = [r, g, b].map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * lr + 0.7152 * lg + 0.0722 * lb;
}

/**
 * Rapport de contraste. Le fond est aplati sur lui-même (donc opaque), et le
 * texte est aplati SUR CE FOND : un texte translucide sur un fond translucide
 * se juge tel qu'il s'affiche, pas tel qu'il est écrit.
 */
export function contrastRatio(fg, bg, page = '#FFFFFF') {
  const flatBg = flatten(bg, page);
  const bgHex = `rgba(${flatBg.r}, ${flatBg.g}, ${flatBg.b}, 1)`;
  const l1 = relativeLuminance(fg, bgHex);
  const l2 = relativeLuminance(bgHex);
  const [hi, lo] = l1 > l2 ? [l1, l2] : [l2, l1];
  return (hi + 0.05) / (lo + 0.05);
}

/** `#RRGGBBAA` (alpha omis quand il vaut 1), pour les exports natifs. */
export function toHex8(value) {
  const { r, g, b, a } = parseColor(value);
  const pair = (n) =>
    Math.round(Math.min(Math.max(n, 0), 255))
      .toString(16)
      .padStart(2, '0')
      .toUpperCase();
  const alpha = a >= 1 ? '' : pair(a * 255);
  return `${pair(r)}${pair(g)}${pair(b)}${alpha}`;
}
