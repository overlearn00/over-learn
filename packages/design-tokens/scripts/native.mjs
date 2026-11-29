/**
 * EXPORTS NATIFS — Swift (iOS) et Kotlin (Android).
 *
 * Ce fichier ne décide AUCUNE valeur : il traduit `tokens.json` dans deux
 * langages. Toute valeur écrite ici viendrait contredire la source unique, et
 * la dérive de la CI la rattraperait — mais après qu'elle soit entrée.
 *
 * Trois conversions n'ont pas d'équivalent littéral entre le CSS et les
 * plateformes natives. Elles sont décidées une fois, ici, et expliquées sur
 * place (ADR 0060) :
 *
 *   1. `rem` -> point. Un `rem` vaut 16 px à la taille de texte par défaut ;
 *      un point iOS / un `dp` Android valent la même chose à l'échelle 1. La
 *      conversion est donc `× 16`, et le réglage de taille de texte du système
 *      (Dynamic Type, font scale) fait ensuite son travail — c'est lui qui
 *      remplace le `--ol-text-scale` du web.
 *
 *   2. `clamp(min, préférée, max)` des quatre tailles de titre. Il n'existe pas
 *      d'équivalent natif : la largeur de la fenêtre ne commande pas la taille
 *      du texte sur mobile, le réglage d'accessibilité le fait. On exporte donc
 *      la BORNE BASSE (la taille garantie, celle du petit écran) et, à côté, le
 *      `Font.TextStyle` qui laisse le système la faire grandir. Prendre la borne
 *      haute donnerait un titre de 56 points sur un iPhone SE.
 *
 *   3. `ch` (mesures de lecture : 68ch, 65ch). Aucune unité native ne compte en
 *      caractères. `1ch` est la largeur du zéro de la police ; pour Lexend à
 *      16 points elle vaut très près de 8 points. Le facteur est donc 8, écrit
 *      une fois dans `CH_IN_POINTS` et non recopié.
 *
 * Ce qui n'est PAS exporté, et c'est voulu :
 *   - les primitives : un composant ne doit jamais en référencer une (ADR 0003) ;
 *   - le contrôle de contraste : fait une fois sur `tokens.json` par
 *     `check-contrast.mjs`, pour les trois plateformes.
 */
import {
  tokens,
  MODES,
  semanticColors,
  semanticModeless,
  MODELESS_GROUPS,
  parseColor,
  toHex8,
} from './lib.mjs';

const REM_IN_POINTS = 16;
const CH_IN_POINTS = 8;

/* --- Noms ------------------------------------------------------------------ */

const camel = (key) => key.replace(/[.-](\w)/g, (_, c) => c.toUpperCase());
const pascal = (key) => {
  const c = camel(key);
  return c.charAt(0).toUpperCase() + c.slice(1);
};

/* --- Longueurs ------------------------------------------------------------- */

/** Le nombre tel qu'il s'écrit dans du code : « 16 » et non « 16.0000 ». */
function number(value) {
  const rounded = Math.round(value * 1e4) / 1e4;
  return Number.isInteger(rounded) ? String(rounded) : String(rounded);
}

/**
 * Une longueur CSS en points. Refuse ce qu'elle ne sait pas lire plutôt que de
 * deviner : une unité inconnue qui sortirait à zéro serait une marge disparue
 * que personne ne verrait avant la capture d'écran.
 */
export function lengthInPoints(raw) {
  const value = String(raw).trim();

  const clamp = /^clamp\(\s*([^,]+),[^,]+,\s*([^)]+)\)$/.exec(value);
  if (clamp) return lengthInPoints(clamp[1]);

  const match = /^(-?[\d.]+)(rem|px|ch|em)?$/.exec(value);
  if (!match) throw new Error(`Longueur illisible pour un export natif : ${raw}`);

  const n = Number(match[1]);
  switch (match[2]) {
    case 'rem':
      return n * REM_IN_POINTS;
    case 'ch':
      return n * CH_IN_POINTS;
    case 'em':
      return n; // letter-spacing : un ratio, pas une longueur. Rendu tel quel.
    case 'px':
    case undefined:
      return n;
    default:
      throw new Error(`Unité non prise en charge : ${raw}`);
  }
}

/* --- Tables de correspondance assumées ------------------------------------- */

/**
 * Taille de texte -> style de texte du système.
 *
 * Ce n'est pas une valeur de design : c'est le RÔLE de chaque taille, qui dit
 * au système de quelle courbe de Dynamic Type elle doit suivre la croissance.
 * Elle vit ici, et nulle part dans une vue — une vue qui choisirait son
 * `relativeTo:` déciderait d'accessibilité.
 */
const TEXT_STYLE = {
  xs: 'caption',
  sm: 'footnote',
  base: 'subheadline',
  md: 'body',
  lg: 'title3',
  xl: 'title2',
  '2xl': 'title',
  '3xl': 'largeTitle',
};

/** Graisse numérique -> graisse nommée (les deux plateformes nomment pareil). */
const WEIGHT = { 400: 'regular', 500: 'medium', 600: 'semibold', 700: 'bold' };

/**
 * Familles de police : le CSS nomme une variable posée par `next/font`
 * (`var(--ol-font-lexend)`), qui n'a aucun sens hors du navigateur. On en tire
 * un nom LOGIQUE ; le nom PostScript du fichier embarqué est écrit une seule
 * fois côté application (`FontRegistry.swift`), parce qu'il décrit le fichier,
 * pas le token.
 */
function familyCase(rawValue) {
  const variable = /var\(--ol-font-([a-z0-9-]+)\)/.exec(String(rawValue));
  if (variable) return camel(variable[1]);
  // Aucune variable : c'est la pile système (le `mono` de la charte).
  return 'systemMonospaced';
}

/* --- Lecture des références brutes ----------------------------------------- */

/** La référence telle qu'écrite dans tokens.json, sans la résoudre. */
function rawRef(group, key) {
  const raw = tokens.semantic[group]?.[key];
  const match = /^\{([^}]+)\}$/.exec(String(raw));
  return match ? match[1] : null;
}

/** La clé de primitive derrière un token semantic (« fontSize.lg » -> « lg »). */
function primitiveKey(group, key) {
  const ref = rawRef(group, key);
  if (!ref?.startsWith('primitives.')) return null;
  const rest = ref.slice('primitives.'.length);
  return rest.slice(rest.indexOf('.') + 1);
}

/** Les clés d'un groupe semantic, `$commentaires` exclus. */
const groupKeys = (group) =>
  Object.keys(tokens.semantic[group] ?? {}).filter((key) => !key.startsWith('$'));

/* --- Ombres ---------------------------------------------------------------- */

/**
 * `0 0.125rem 0.25rem var(--color-shadow-soft), 0 0.5rem 1rem var(...)` ->
 * une ou plusieurs couches, chacune avec son décalage, son flou et son TOKEN de
 * couleur. On garde le token et non la couleur : une ombre doit changer avec le
 * mode, comme sur le web.
 */
function shadowLayers(value) {
  if (String(value).trim() === 'none') return [];
  return String(value)
    .split(/,(?![^(]*\))/)
    .map((layer) => {
      const parts = layer.trim().split(/\s+/);
      const colorVar = /var\(--color-([a-z0-9-]+)\)/.exec(layer);
      if (!colorVar) throw new Error(`Ombre sans token de couleur : ${layer}`);
      return {
        x: lengthInPoints(parts[0]),
        y: lengthInPoints(parts[1]),
        blur: lengthInPoints(parts[2]),
        colorToken: colorVar[1].replaceAll('-', '.'),
      };
    });
}

/**
 * Le token de couleur d'une ombre, écrit en clé de `semantic.color`.
 * `shadow-soft` du CSS correspond à `shadow.soft` de tokens.json ; si la clé
 * n'existe pas, c'est une faute de frappe et non un cas à tolérer.
 */
function colorTokenCase(dotted) {
  const table = tokens.semantic.color.light;
  if (table[dotted] === undefined) {
    throw new Error(`Ombre : couleur semantic inconnue (${dotted}).`);
  }
  return camel(dotted);
}

/* --- Couche composant ------------------------------------------------------ */

/**
 * Les 114 tokens de composant, rangés par ce vers quoi ils pointent. Un token
 * qui pointe vers une couleur reste un TOKEN (il change avec le mode) ; les
 * autres portent la valeur du token semantic visé.
 */
function componentTargets() {
  const out = [];
  for (const [key, raw] of Object.entries(tokens.component)) {
    if (key.startsWith('$')) continue;
    const match = /^\{semantic\.([^.]+)\.(.+)\}$/.exec(String(raw));
    if (!match) throw new Error(`Token de composant illisible : ${key} = ${raw}`);
    out.push({ key, group: match[1], target: match[2] });
  }
  return out;
}

/* --- Swift ----------------------------------------------------------------- */

const swiftColor = (value) => {
  const { r, g, b, a } = parseColor(value);
  const n = (v) => (v / 255).toFixed(4);
  return `Color(.sRGB, red: ${n(r)}, green: ${n(g)}, blue: ${n(b)}, opacity: ${a.toFixed(4)})`;
};

export function swiftTokens() {
  const modeless = semanticModeless();
  const light = semanticColors('light');
  const colorKeys = Object.keys(light);
  const out = [];

  out.push(
    '// GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.',
    '// Régénérer : pnpm tokens:build. La CI échoue si ce fichier diverge de la source.',
    '//',
    '// Trois couches, comme sur le web : primitives -> semantic -> component.',
    "// Les primitives ne sont PAS exportées : un composant n'en référence jamais une.",
    '',
    'import CoreGraphics',
    'import SwiftUI',
    '',
  );

  /* -- Couleurs : les deux modes, et un accès par token -- */
  out.push(
    'public enum OverLearnTheme {',
    `${MODES.map((mode) => {
      const colors = semanticColors(mode);
      return `    public enum ${pascal(mode)} {\n${Object.entries(colors)
        .map(([k, v]) => `        public static let ${camel(k)} = ${swiftColor(v)}`)
        .join('\n')}\n    }`;
    }).join('\n')}`,
    '',
    '    /// Les couleurs semantic, nommées. Un écran demande un TOKEN et le mode',
    "    /// courant ; il ne choisit jamais entre deux tableaux lui-même, sinon le",
    '    /// réglage « Automatique / Clair / Sombre » devrait être relu partout.',
    '    public enum ColorToken: String, CaseIterable, Sendable {',
    ...colorKeys.map((key) => `        case ${camel(key)} = "${key}"`),
    '    }',
    '',
    '    public static func color(_ token: ColorToken, _ scheme: ColorScheme) -> Color {',
    '        scheme == .dark ? dark(token) : light(token)',
    '    }',
    '',
    '    public static func light(_ token: ColorToken) -> Color {',
    '        switch token {',
    ...colorKeys.map((key) => `        case .${camel(key)}: return Light.${camel(key)}`),
    '        }',
    '    }',
    '',
    '    public static func dark(_ token: ColorToken) -> Color {',
    '        switch token {',
    ...colorKeys.map((key) => `        case .${camel(key)}: return Dark.${camel(key)}`),
    '        }',
    '    }',
    '}',
    '',
  );

  /* -- Familles de police -- */
  const families = groupKeys('typography')
    .filter((key) => key.startsWith('font.'))
    .map((key) => ({ key, case: familyCase(modeless.typography[key]) }));
  const uniqueFamilies = [...new Set(families.map((f) => f.case))];

  out.push(
    '/// Les familles de la charte, en noms LOGIQUES. Le nom PostScript du fichier',
    "/// embarqué est résolu côté application : il décrit le fichier, pas le token.",
    'public enum OverLearnFontFamily: String, CaseIterable, Sendable {',
    ...uniqueFamilies.map((name) => `    case ${name} = "${name}"`),
    '}',
    '',
  );

  /* -- Typographie -- */
  out.push(
    '/// Une taille de texte : la taille PLANCHER (la borne basse du `clamp` du web,',
    '/// ou la valeur fixe) et le style système dont elle suit la croissance quand le',
    '/// lecteur agrandit le texte. Les deux ensemble, jamais l’une sans l’autre.',
    '/// Une graisse. Elle porte les DEUX formes : le nombre du CSS, qui sert à',
    '/// retrouver le nom PostScript de la police embarquée, et la graisse de',
    '/// SwiftUI. Sans le nombre, il faudrait deviner à rebours ce que vaut un',
    '/// `Font.Weight` — et il ne se lit pas.',
    'public struct OverLearnFontWeight: Sendable, Equatable {',
    '    public let numeric: Int',
    '    public let swiftUI: Font.Weight',
    '',
    '    public init(numeric: Int, swiftUI: Font.Weight) {',
    '        self.numeric = numeric',
    '        self.swiftUI = swiftUI',
    '    }',
    '}',
    '',
    'public struct OverLearnTextSize: Sendable {',
    '    public let points: CGFloat',
    '    public let relativeTo: Font.TextStyle',
    '',
    '    public init(points: CGFloat, relativeTo: Font.TextStyle) {',
    '        self.points = points',
    '        self.relativeTo = relativeTo',
    '    }',
    '}',
    '',
    'public enum OverLearnTypography {',
  );
  for (const key of groupKeys('typography')) {
    const value = modeless.typography[key];
    const name = camel(key);
    if (key.startsWith('font.')) {
      out.push(`    public static let ${name} = OverLearnFontFamily.${familyCase(value)}`);
    } else if (key.startsWith('text.')) {
      const pk = primitiveKey('typography', key);
      const style = TEXT_STYLE[pk];
      if (!style) throw new Error(`Aucun style de texte système pour fontSize.${pk}`);
      out.push(
        `    public static let ${name} = OverLearnTextSize(points: ${number(
          lengthInPoints(value),
        )}, relativeTo: .${style})`,
      );
    } else if (key.startsWith('leading.')) {
      // Multiplicateur, comme en CSS. SwiftUI veut un ESPACEMENT en points :
      // la conversion se fait à l'emploi, avec la taille réelle du texte.
      out.push(`    public static let ${name}: CGFloat = ${number(Number(value))}`);
    } else if (key.startsWith('weight.')) {
      const named = WEIGHT[Number(value)];
      if (!named) throw new Error(`Graisse non nommée : ${value}`);
      out.push(
        `    public static let ${name} = OverLearnFontWeight(numeric: ${Number(
          value,
        )}, swiftUI: .${named})`,
      );
    } else if (key.startsWith('tracking.')) {
      // En `em` : une fraction de la taille du texte, pas des points.
      out.push(`    public static let ${name}Em: CGFloat = ${number(lengthInPoints(value))}`);
    } else {
      throw new Error(`Token de typographie non traité : ${key}`);
    }
  }
  out.push('}', '');

  /* -- Groupes de longueurs -- */
  const SIMPLE = [
    ['space', 'OverLearnSpace', 'Espacements. Les mêmes que le web, en points.'],
    ['shape', 'OverLearnShape', 'Rayons et filets.'],
    ['size', 'OverLearnSize', 'Tailles et mesures de lecture.'],
    [
      'breakpoint',
      'OverLearnBreakpoint',
      "Largeurs de référence. iOS range ses écrans par CLASSE DE TAILLE, pas par\n/// largeur : ces quatre valeurs ne servent donc qu'à retrouver les décisions du\n/// web (une colonne latérale au-delà de 1024) et ne doivent jamais remplacer\n/// `horizontalSizeClass`.",
    ],
  ];
  for (const [group, enumName, doc] of SIMPLE) {
    out.push(`/// ${doc}`, `public enum ${enumName} {`);
    for (const key of groupKeys(group)) {
      const value = modeless[group][key];
      const name = camel(key.replace(new RegExp(`^${group}\\.`), ''));
      if (group === 'size' && key === 'size.grid-columns') {
        out.push(`    public static let ${name} = ${number(Number(value))}`);
        continue;
      }
      out.push(`    public static let ${name}: CGFloat = ${number(lengthInPoints(value))}`);
    }
    out.push('}', '');
  }

  /* -- Durées -- */
  out.push(
    "/// Durées d'animation, en SECONDES (l'unité de SwiftUI ; le CSS les écrit en",
    '/// millisecondes).',
    'public enum OverLearnMotion {',
  );
  for (const key of groupKeys('motion')) {
    const ms = /^([\d.]+)ms$/.exec(String(modeless.motion[key]));
    if (!ms) throw new Error(`Durée illisible : ${modeless.motion[key]}`);
    out.push(
      `    public static let ${camel(key.replace(/^motion\./, ''))}: Double = ${number(
        Number(ms[1]) / 1000,
      )}`,
    );
  }
  out.push('}', '');

  /* -- Ombres -- */
  out.push(
    '/// Une couche d’ombre. `blur` est le flou CSS ; SwiftUI veut un RAYON, qui en',
    '/// vaut la moitié — la conversion est écrite ici une fois, et pas dans une vue.',
    'public struct OverLearnShadowLayer: Sendable {',
    '    public let x: CGFloat',
    '    public let y: CGFloat',
    '    public let blur: CGFloat',
    '    public let color: OverLearnTheme.ColorToken',
    '',
    '    public var radius: CGFloat { blur / 2 }',
    '',
    '    public init(x: CGFloat, y: CGFloat, blur: CGFloat, color: OverLearnTheme.ColorToken) {',
    '        self.x = x',
    '        self.y = y',
    '        self.blur = blur',
    '        self.color = color',
    '    }',
    '}',
    '',
    'public struct OverLearnShadowStyle: Sendable {',
    '    public let layers: [OverLearnShadowLayer]',
    '',
    '    public init(layers: [OverLearnShadowLayer]) { self.layers = layers }',
    '}',
    '',
    'public enum OverLearnShadow {',
  );
  for (const key of groupKeys('shadow')) {
    const layers = shadowLayers(modeless.shadow[key]);
    const name = camel(key.replace(/^shadow\./, ''));
    const body = layers
      .map(
        (l) =>
          `        OverLearnShadowLayer(x: ${number(l.x)}, y: ${number(l.y)}, blur: ${number(
            l.blur,
          )}, color: .${colorTokenCase(l.colorToken)}),`,
      )
      .join('\n');
    out.push(
      `    public static let ${name} = OverLearnShadowStyle(layers: [${
        layers.length === 0 ? '' : `\n${body}\n    `
      }])`,
    );
  }
  out.push('}', '');

  /* -- Couche composant -- */
  out.push(
    '/// LA COUCHE COMPOSANT. Un composant lit ici, et jamais dans les couches du',
    '/// dessus : c’est la règle de l’ADR 0003, et c’est ce qui permet de changer le',
    '/// bouton primaire sans relire les écrans.',
    '///',
    "/// Un token de couleur reste un TOKEN (il change avec le mode) ; les autres",
    '/// portent la valeur du token semantic visé.',
    'public enum OverLearnComponent {',
  );
  for (const { key, group, target } of componentTargets()) {
    const name = camel(key);
    if (group === 'color') {
      out.push(`    public static let ${name} = OverLearnTheme.ColorToken.${camel(target)}`);
    } else if (group === 'typography') {
      // `tracking.*` sort en `…Em` : la valeur est un RATIO de la taille du
      // texte, pas des points, et le nom doit le dire.
      const suffix = target.startsWith('tracking.') ? 'Em' : '';
      out.push(`    public static let ${name} = OverLearnTypography.${camel(target)}${suffix}`);
    } else if (group === 'shadow') {
      out.push(`    public static let ${name} = OverLearnShadow.${camel(target.replace(/^shadow\./, ''))}`);
    } else {
      const enumName = { space: 'OverLearnSpace', shape: 'OverLearnShape', size: 'OverLearnSize' }[
        group
      ];
      if (!enumName) throw new Error(`Groupe semantic inattendu pour ${key} : ${group}`);
      out.push(
        `    public static let ${name} = ${enumName}.${camel(
          target.replace(new RegExp(`^${group}\\.`), ''),
        )}`,
      );
    }
  }
  out.push('}', '');

  return { swift: out.join('\n'), counts: countsOf(light, modeless) };
}

function countsOf(light, modeless) {
  return {
    colors: Object.keys(light).length,
    modeless: MODELESS_GROUPS.reduce((n, g) => n + Object.keys(modeless[g]).length, 0),
    components: componentTargets().length,
  };
}

/* --- Kotlin ---------------------------------------------------------------- */

const kotlinColor = (value) => {
  const hex = toHex8(value);
  const argb = hex.length === 8 ? hex.slice(6, 8) + hex.slice(0, 6) : `FF${hex}`;
  return `Color(0x${argb})`;
};

export function kotlinTokens() {
  const modeless = semanticModeless();
  const light = semanticColors('light');
  const colorKeys = Object.keys(light);
  const out = [];

  out.push(
    '// GÉNÉRÉ depuis packages/design-tokens/tokens.json — ne pas éditer.',
    '// Régénérer : pnpm tokens:build.',
    '//',
    "// Android vient APRÈS iOS (plan `docs/plan-ios.md`, section ANDROID). Ce fichier",
    "// est tenu à jour dès maintenant pour qu'une divergence casse ici, à la",
    '// génération, et non six mois plus tard au premier écran Compose.',
    '',
    'package fr.overlearn.designtokens',
    '',
    'import androidx.compose.ui.graphics.Color',
    'import androidx.compose.ui.text.font.FontWeight',
    'import androidx.compose.ui.unit.dp',
    'import androidx.compose.ui.unit.sp',
    '',
    'object OverLearnTheme {',
    `${MODES.map((mode) => {
      const colors = semanticColors(mode);
      return `    object ${pascal(mode)} {\n${Object.entries(colors)
        .map(([k, v]) => `        val ${camel(k)} = ${kotlinColor(v)}`)
        .join('\n')}\n    }`;
    }).join('\n')}`,
    '',
    '    enum class ColorToken(val key: String) {',
    ...colorKeys.map((key) => `        ${camel(key).toUpperCase()}("${key}"),`),
    '    }',
    '',
    '    fun color(token: ColorToken, dark: Boolean): Color = if (dark) dark(token) else light(token)',
    '',
    '    fun light(token: ColorToken): Color = when (token) {',
    ...colorKeys.map(
      (key) => `        ColorToken.${camel(key).toUpperCase()} -> Light.${camel(key)}`,
    ),
    '    }',
    '',
    '    fun dark(token: ColorToken): Color = when (token) {',
    ...colorKeys.map(
      (key) => `        ColorToken.${camel(key).toUpperCase()} -> Dark.${camel(key)}`,
    ),
    '    }',
    '}',
    '',
  );

  const families = [
    ...new Set(
      groupKeys('typography')
        .filter((key) => key.startsWith('font.'))
        .map((key) => familyCase(modeless.typography[key])),
    ),
  ];
  out.push(
    'enum class OverLearnFontFamily(val key: String) {',
    ...families.map((name) => `    ${name.toUpperCase()}("${name}"),`),
    '}',
    '',
    'data class OverLearnTextSize(val sp: androidx.compose.ui.unit.TextUnit)',
    '',
    'object OverLearnTypography {',
  );
  for (const key of groupKeys('typography')) {
    const value = modeless.typography[key];
    const name = camel(key);
    if (key.startsWith('font.')) {
      out.push(`    val ${name} = OverLearnFontFamily.${familyCase(value).toUpperCase()}`);
    } else if (key.startsWith('text.')) {
      out.push(
        `    val ${name} = OverLearnTextSize(${number(lengthInPoints(value))}.sp)`,
      );
    } else if (key.startsWith('leading.')) {
      out.push(`    const val ${name} = ${number(Number(value))}f`);
    } else if (key.startsWith('weight.')) {
      out.push(`    val ${name} = FontWeight(${Number(value)})`);
    } else if (key.startsWith('tracking.')) {
      out.push(`    const val ${name}Em = ${number(lengthInPoints(value))}f`);
    }
  }
  out.push('}', '');

  for (const [group, objectName] of [
    ['space', 'OverLearnSpace'],
    ['shape', 'OverLearnShape'],
    ['size', 'OverLearnSize'],
    ['breakpoint', 'OverLearnBreakpoint'],
  ]) {
    out.push(`object ${objectName} {`);
    for (const key of groupKeys(group)) {
      const value = modeless[group][key];
      const name = camel(key.replace(new RegExp(`^${group}\\.`), ''));
      if (group === 'size' && key === 'size.grid-columns') {
        out.push(`    const val ${name} = ${number(Number(value))}`);
        continue;
      }
      out.push(`    val ${name} = ${number(lengthInPoints(value))}.dp`);
    }
    out.push('}', '');
  }

  out.push('object OverLearnMotion {');
  for (const key of groupKeys('motion')) {
    const ms = /^([\d.]+)ms$/.exec(String(modeless.motion[key]));
    out.push(`    const val ${camel(key.replace(/^motion\./, ''))}Millis = ${Number(ms[1])}`);
  }
  out.push('}', '');

  out.push(
    'data class OverLearnShadowLayer(',
    '    val xDp: Float,',
    '    val yDp: Float,',
    '    val blurDp: Float,',
    '    val color: OverLearnTheme.ColorToken,',
    ')',
    '',
    'data class OverLearnShadowStyle(val layers: List<OverLearnShadowLayer>)',
    '',
    'object OverLearnShadow {',
  );
  for (const key of groupKeys('shadow')) {
    const layers = shadowLayers(modeless.shadow[key]);
    const name = camel(key.replace(/^shadow\./, ''));
    const body = layers
      .map(
        (l) =>
          `        OverLearnShadowLayer(${number(l.x)}f, ${number(l.y)}f, ${number(
            l.blur,
          )}f, OverLearnTheme.ColorToken.${colorTokenCase(l.colorToken).toUpperCase()}),`,
      )
      .join('\n');
    out.push(
      `    val ${name} = OverLearnShadowStyle(listOf(${
        layers.length === 0 ? '' : `\n${body}\n    `
      }))`,
    );
  }
  out.push('}', '');

  out.push('object OverLearnComponent {');
  for (const { key, group, target } of componentTargets()) {
    const name = camel(key);
    if (group === 'color') {
      out.push(
        `    val ${name} = OverLearnTheme.ColorToken.${camel(target).toUpperCase()}`,
      );
    } else if (group === 'typography') {
      const suffix = target.startsWith('tracking.') ? 'Em' : '';
      out.push(`    val ${name} = OverLearnTypography.${camel(target)}${suffix}`);
    } else if (group === 'shadow') {
      out.push(`    val ${name} = OverLearnShadow.${camel(target.replace(/^shadow\./, ''))}`);
    } else {
      const objectName = { space: 'OverLearnSpace', shape: 'OverLearnShape', size: 'OverLearnSize' }[
        group
      ];
      out.push(
        `    val ${name} = ${objectName}.${camel(target.replace(new RegExp(`^${group}\\.`), ''))}`,
      );
    }
  }
  out.push('}', '');

  return out.join('\n');
}
