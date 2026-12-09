#!/usr/bin/env node
/**
 * BARRIÈRE « avatar-vocabulaire » — les TROIS clients dessinent les MÊMES pièces.
 *
 * Pourquoi elle existe (ADR 0051). L'avatar n'est pas une image : c'est une
 * composition de FORMES, désignées par une clé (`shape_key`) qu'Aïda choisit en
 * base. Chaque client redessine ces formes dans sa propre technologie — SVG sur
 * le web, `Path` en SwiftUI, `Path` en Compose. Trois dessins, un vocabulaire.
 *
 * Le défaut que cette barrière empêche est silencieux et c'est le pire genre :
 * une pièce publiée s'affiche sur le web et laisse un TROU sur iOS ou sur
 * Android. Personne ne voit d'erreur, aucun test ne tombe — un enfant voit sa
 * coiffure disparaître en changeant d'appareil.
 *
 * Ce qu'elle compare, et ce qu'elle NE compare pas. Elle lit les TROIS
 * vocabulaires dans le code des trois plateformes et exige qu'ils soient
 * identiques — le web reste la référence, et chaque client natif est comparé à
 * lui, donc un écart entre iOS et Android se voit aussi. Elle ne lit PAS la base : la liste publiée vit dans Postgres, et
 * une barrière de CI sans base ne peut pas l'interroger. C'est le travail de la
 * tâche « une géométrie, un fichier » (`packages/avatar/shapes.json`) de
 * supprimer cette recopie — d'ici là, cette barrière tient la parité des trois
 * clients, et une clé publiée sans dessin reste à vérifier à la main avec Aïda.
 *
 * CE QU'ELLE NE PEUT PAS VOIR, et c'est écrit plutôt que caché : un TRACÉ
 * retouché. Les trois fichiers de dessin portent les mêmes nombres dans le même
 * repère de 120 × 120, mais rien ici ne les compare — seul le vocabulaire est
 * tenu.
 *
 * Usage : node scripts/check-avatar-shapes.mjs
 */
import { readFileSync } from 'node:fs';

const WEB = 'apps/web/components/avatar.tsx';
const SWIFT = 'apps/ios/OverlearnKit/Sources/OverlearnKit/Child/AvatarShapes.swift';
const KOTLIN = 'apps/android/core/src/main/kotlin/fr/overlearn/core/enfant/FormesDAvatar.kt';

const web = readFileSync(WEB, 'utf8');
const swift = readFileSync(SWIFT, 'utf8');
const kotlin = readFileSync(KOTLIN, 'utf8');
const erreurs = [];

/** Les membres d'une liste `const NOM = ['a', 'b'] as const;` côté web. */
function listeWeb(nom) {
  const bloc = new RegExp(`const ${nom} = \\[([^\\]]*)\\]`).exec(web);
  if (!bloc) {
    erreurs.push(`${WEB} : la liste ${nom} n'existe plus — barrière à relire.`);
    return null;
  }
  return [...bloc[1].matchAll(/'([a-z]+)'/g)].map((m) => m[1]).sort();
}

/** Les `case` d'une énumération Swift `enum Nom: String`. */
function enumSwift(nom) {
  const bloc = new RegExp(`enum ${nom}: String[^{]*\\{([\\s\\S]*?)\\n\\}`).exec(swift);
  if (!bloc) {
    erreurs.push(`${SWIFT} : l'énumération ${nom} n'existe plus — barrière à relire.`);
    return null;
  }
  return [...bloc[1].matchAll(/^\s*case ([a-z]+)\s*$/gm)].map((m) => m[1]).sort();
}

/**
 * Les membres d'une énumération Kotlin `enum class Nom { COURT, LONG, ... }`.
 *
 * Elles sont en MAJUSCULES côté Kotlin (la convention du langage, que `ktlint`
 * impose) et le mot de la clé est leur minuscule : la comparaison se fait donc
 * sur `name.lowercase()`, exactement comme `FormeDeCheveux.code` le calcule.
 */
function enumKotlin(nom) {
  const bloc = new RegExp(`enum class ${nom}\\s*\\{([\\s\\S]*?)\\n\\s*;`).exec(kotlin);
  if (!bloc) {
    erreurs.push(`${KOTLIN} : l'énumération ${nom} n'existe plus — barrière à relire.`);
    return null;
  }
  return [...bloc[1].matchAll(/^\s*([A-Z][A-Z0-9_]*),\s*$/gm)]
    .map((m) => m[1].toLowerCase())
    .sort();
}

/**
 * Les clés littérales d'un préfixe dans le code web (`acc-lunettes`, `bg-uni`).
 * Les accessoires et les fonds n'ont pas de liste déclarée côté web : ils sont
 * comparés un par un dans le JSX, et c'est cette comparaison qui est la liste.
 */
function litterauxWeb(prefixe) {
  const trouvees = new Set(
    [...web.matchAll(new RegExp(`'${prefixe}-([a-z]+)'`, 'g'))].map((m) => m[1]),
  );
  return [...trouvees].sort();
}

/**
 * Compare deux vocabulaires et DIT OÙ RÉPARER : une barrière qui signale un
 * écart sans nommer le fichier à ouvrir se contourne au lieu de se corriger.
 */
function compare(quoi, cote, natif, ou = { web: WEB, natif: `${SWIFT} et AvatarArt.swift` }) {
  if (!cote || !natif) return;
  const manquantes = cote.filter((k) => !natif.includes(k));
  const enTrop = natif.filter((k) => !cote.includes(k));
  if (manquantes.length) {
    erreurs.push(
      `${quoi} : ${manquantes.join(', ')} — dessinée sur le web, PAS sur ${ou.client} ` +
        `(un enfant verrait le repli au lieu du dessin). À ajouter dans ${ou.natif}.`,
    );
  }
  if (enTrop.length) {
    erreurs.push(
      `${quoi} : ${enTrop.join(', ')} — dessinée sur ${ou.client}, PAS sur le web ` +
        `(une pièce qui ne vivrait que sur un client). À ajouter dans ${ou.web}.`,
    );
  }
}

/** Les deux clients natifs, comparés au web l'un après l'autre. */
function compareLesTrois(quoi, cote, ios, android, ou) {
  compare(quoi, cote, ios, { web: ou.web, natif: ou.ios, client: 'iOS' });
  compare(quoi, cote, android, { web: ou.web, natif: ou.android, client: 'Android' });
}

/**
 * LES ICÔNES DE BADGE — même famille de défaut, même barrière.
 *
 * `badges.icon_name` est une DONNÉE qu'Aïda remplit, et chaque client tient un
 * registre de dessins pour ces noms. Un nom dessiné d'un seul côté donne, sur
 * l'autre, le pictogramme de repli (`award`) : le badge reste visible, mais il
 * ne ressemble plus à lui-même d'un appareil à l'autre. La comparaison porte
 * donc sur les noms dessinés, le repli exclu — iOS et Android l'embarquent avec
 * les autres, le web l'importe à part.
 */
const ICONES_WEB = 'apps/web/components/badge-icon.tsx';
const ICONES_IOS = 'apps/ios/Overlearn/Child/BadgeViews.swift';
const ICONES_ANDROID =
  'apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ProgresEcran.kt';
const iconesWeb = readFileSync(ICONES_WEB, 'utf8');
const iconesIos = readFileSync(ICONES_IOS, 'utf8');
const iconesAndroid = readFileSync(ICONES_ANDROID, 'utf8');

const registreWeb = /const BADGE_ICONS = \{([\s\S]*?)\}/.exec(iconesWeb);
const registreIos = /private static let embarquees: Set<String> = \[([\s\S]*?)\]/.exec(iconesIos);
const registreAndroid = /ICONES_DE_BADGE: Map<String, Int> = mapOf\(([\s\S]*?)\n\)/.exec(
  iconesAndroid,
);
const manquant = [
  [registreWeb, ICONES_WEB],
  [registreIos, ICONES_IOS],
  [registreAndroid, ICONES_ANDROID],
].find(([trouve]) => !trouve);
if (manquant) {
  erreurs.push(`registre d'icônes de badge introuvable dans ${manquant[1]} — barrière à relire.`);
} else {
  const nomsWeb = [...registreWeb[1].matchAll(/^\s*([a-z]+):/gm)].map((m) => m[1]).sort();
  const sansRepli = (noms) => noms.filter((nom) => nom && nom !== 'award').sort();
  const nomsIos = sansRepli([...registreIos[1].matchAll(/'|"([a-z]+)"/g)].map((m) => m[1]));
  const nomsAndroid = sansRepli(
    [...registreAndroid[1].matchAll(/"([a-z_]+)" to R\.drawable\./g)].map((m) => m[1]),
  );
  compareLesTrois('icônes de badge', nomsWeb, nomsIos, nomsAndroid, {
    web: ICONES_WEB,
    ios: `${ICONES_IOS}, plus l'export du PDF par scripts/ios-icones.mjs`,
    android: `${ICONES_ANDROID}, plus l'export par scripts/icones-android.mjs`,
  });
}

const OU = {
  web: WEB,
  ios: `${SWIFT} et AvatarArt.swift`,
  android: `${KOTLIN} et ui/enfant/AvatarDessin.kt`,
};

compareLesTrois(
  'coiffures',
  listeWeb('HAIR_SHAPES'),
  enumSwift('AvatarHairForm'),
  enumKotlin('FormeDeCheveux'),
  OU,
);
compareLesTrois(
  'tenues',
  listeWeb('OUTFIT_STYLES'),
  enumSwift('AvatarOutfitStyle'),
  enumKotlin('StyleDeTenue'),
  OU,
);
compareLesTrois(
  'accessoires',
  litterauxWeb('acc'),
  enumSwift('AvatarAccessory'),
  enumKotlin('AccessoireDAvatar'),
  OU,
);
compareLesTrois(
  'fonds',
  litterauxWeb('bg'),
  enumSwift('AvatarBackground'),
  enumKotlin('FondDAvatar'),
  OU,
);

// LES BORNES DES NUANCES, numériques et donc invisibles d'une énumération :
// huit teints, quatre nuances de cheveux. Un client qui en accepterait neuf
// rendrait une couleur qui n'existe pas dans les tokens.
const bornesWeb = {
  teints: /\^skin-\(\[1-(\d)\]\)\$/.exec(web)?.[1],
  nuances: /\(\?:-t\(\[1-(\d)\]\)\)\?/.exec(web)?.[1],
};
const bornesIos = {
  teints: /\(1\.\.\.(\d)\)\.contains\(shade\).*skin/s.exec(swift) ? '8' : null,
  nuances: null,
};
if (bornesWeb.teints && !swift.includes(`(1...${bornesWeb.teints}).contains(shade)`)) {
  erreurs.push(
    `teints : le web en accepte ${bornesWeb.teints}, iOS ne borne pas pareil ` +
      `(cherche « (1...${bornesWeb.teints}).contains(shade) » dans ${SWIFT}).`,
  );
}
if (bornesWeb.nuances && !swift.includes(`(1...${bornesWeb.nuances}).contains(shade)`)) {
  erreurs.push(
    `nuances de cheveux : le web en accepte ${bornesWeb.nuances}, iOS ne borne pas pareil.`,
  );
}

// Côté Kotlin les deux bornes sont des CONSTANTES NOMMÉES, et c'est ce qui les
// rend lisibles d'ici : `TEINTS` et `NUANCES_DE_CHEVEUX` dans `FormeDAvatar`.
const bornesKotlin = {
  teints: /TEINTS: Int = (\d+)/.exec(kotlin)?.[1],
  nuances: /NUANCES_DE_CHEVEUX: Int = (\d+)/.exec(kotlin)?.[1],
};
if (bornesWeb.teints && bornesKotlin.teints !== bornesWeb.teints) {
  erreurs.push(
    `teints : le web en accepte ${bornesWeb.teints}, Android ${bornesKotlin.teints ?? 'aucun'} ` +
      `(cherche « TEINTS » dans ${KOTLIN}).`,
  );
}
if (bornesWeb.nuances && bornesKotlin.nuances !== bornesWeb.nuances) {
  erreurs.push(
    `nuances de cheveux : le web en accepte ${bornesWeb.nuances}, ` +
      `Android ${bornesKotlin.nuances ?? 'aucune'} (cherche « NUANCES_DE_CHEVEUX » dans ${KOTLIN}).`,
  );
}
void bornesIos;

if (erreurs.length) {
  console.error('[avatar-vocabulaire] les trois clients ne dessinent pas les mêmes pièces :');
  for (const e of erreurs) console.error(`  - ${e}`);
  process.exit(1);
}

console.log('[avatar-vocabulaire] web, iOS et Android dessinent les mêmes pièces.');
