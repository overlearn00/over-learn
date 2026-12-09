#!/usr/bin/env node
/**
 * BARRIÈRE « avatar-vocabulaire » — le web et iOS dessinent les MÊMES pièces.
 *
 * Pourquoi elle existe (ADR 0051). L'avatar n'est pas une image : c'est une
 * composition de FORMES, désignées par une clé (`shape_key`) qu'Aïda choisit en
 * base. Chaque client redessine ces formes dans sa propre technologie — SVG sur
 * le web, `Path` en SwiftUI. Deux dessins, un vocabulaire.
 *
 * Le défaut que cette barrière empêche est silencieux et c'est le pire genre :
 * une pièce publiée s'affiche sur le web et laisse un TROU sur iOS. Personne ne
 * voit d'erreur, aucun test ne tombe — un enfant voit sa coiffure disparaître.
 *
 * Ce qu'elle compare, et ce qu'elle NE compare pas. Elle lit les deux
 * vocabulaires dans le code des deux plateformes et exige qu'ils soient
 * identiques. Elle ne lit PAS la base : la liste publiée vit dans Postgres, et
 * une barrière de CI sans base ne peut pas l'interroger. C'est le travail de la
 * tâche « une géométrie, un fichier » (`packages/avatar/shapes.json`) de
 * supprimer cette recopie — d'ici là, cette barrière tient la parité des deux
 * clients, et une clé publiée sans dessin reste à vérifier à la main avec Aïda.
 *
 * Usage : node scripts/check-avatar-shapes.mjs
 */
import { readFileSync } from 'node:fs';

const WEB = 'apps/web/components/avatar.tsx';
const SWIFT = 'apps/ios/OverlearnKit/Sources/OverlearnKit/Child/AvatarShapes.swift';

const web = readFileSync(WEB, 'utf8');
const swift = readFileSync(SWIFT, 'utf8');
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
function compare(quoi, cote, ios, ou = { web: WEB, ios: `${SWIFT} et AvatarArt.swift` }) {
  if (!cote || !ios) return;
  const manquantes = cote.filter((k) => !ios.includes(k));
  const enTrop = ios.filter((k) => !cote.includes(k));
  if (manquantes.length) {
    erreurs.push(
      `${quoi} : ${manquantes.join(', ')} — dessinée sur le web, PAS sur iOS ` +
        `(un enfant verrait le repli au lieu du dessin). À ajouter dans ${ou.ios}.`,
    );
  }
  if (enTrop.length) {
    erreurs.push(
      `${quoi} : ${enTrop.join(', ')} — dessinée sur iOS, PAS sur le web ` +
        `(une pièce qui ne vivrait que sur un client). À ajouter dans ${ou.web}.`,
    );
  }
}

/**
 * LES ICÔNES DE BADGE — même famille de défaut, même barrière.
 *
 * `badges.icon_name` est une DONNÉE qu'Aïda remplit, et chaque client tient un
 * registre de dessins pour ces noms. Un nom dessiné d'un seul côté donne, sur
 * l'autre, le pictogramme de repli (`award`) : le badge reste visible, mais il
 * ne ressemble plus à lui-même d'un appareil à l'autre. La comparaison porte
 * donc sur les noms dessinés, le repli exclu — iOS l'embarque avec les autres,
 * le web l'importe à part.
 */
const ICONES_WEB = 'apps/web/components/badge-icon.tsx';
const ICONES_IOS = 'apps/ios/Overlearn/Child/BadgeViews.swift';
const iconesWeb = readFileSync(ICONES_WEB, 'utf8');
const iconesIos = readFileSync(ICONES_IOS, 'utf8');

const registreWeb = /const BADGE_ICONS = \{([\s\S]*?)\}/.exec(iconesWeb);
const registreIos = /private static let embarquees: Set<String> = \[([\s\S]*?)\]/.exec(iconesIos);
if (!registreWeb || !registreIos) {
  erreurs.push(
    `registre d'icônes de badge introuvable dans ${registreWeb ? ICONES_IOS : ICONES_WEB} — barrière à relire.`,
  );
} else {
  const nomsWeb = [...registreWeb[1].matchAll(/^\s*([a-z]+):/gm)].map((m) => m[1]).sort();
  const nomsIos = [...registreIos[1].matchAll(/'|"([a-z]+)"/g)]
    .map((m) => m[1])
    .filter((nom) => nom && nom !== 'award')
    .sort();
  compare('icônes de badge', nomsWeb, nomsIos, {
    web: ICONES_WEB,
    ios: `${ICONES_IOS}, plus l'export du PDF par scripts/ios-icones.mjs`,
  });
}

compare('coiffures', listeWeb('HAIR_SHAPES'), enumSwift('AvatarHairForm'));
compare('tenues', listeWeb('OUTFIT_STYLES'), enumSwift('AvatarOutfitStyle'));
compare('accessoires', litterauxWeb('acc'), enumSwift('AvatarAccessory'));
compare('fonds', litterauxWeb('bg'), enumSwift('AvatarBackground'));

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
void bornesIos;

if (erreurs.length) {
  console.error('[avatar-vocabulaire] les deux clients ne dessinent pas les mêmes pièces :');
  for (const e of erreurs) console.error(`  - ${e}`);
  process.exit(1);
}

console.log('[avatar-vocabulaire] web et iOS dessinent les mêmes pièces.');
