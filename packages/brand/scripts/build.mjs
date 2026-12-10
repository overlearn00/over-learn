#!/usr/bin/env node
/**
 * LES FICHIERS DU LOGO, FABRIQUÉS — géométrie d'un côté, tokens de l'autre.
 *
 * Ce script ne dessine rien : il assemble `../geometrie.mjs` (des nombres) et
 * `../couleurs.mjs` (des tokens résolus) et écrit les SVG dans `../generated/`
 * et `apps/web/public/`. Les fichiers produits sont VERSIONNÉS — un dépôt doit
 * pouvoir servir une favicon sans lancer un build — et la barrière
 * `scripts/check-logo-tokens.mjs` vérifie qu'ils correspondent toujours aux
 * tokens.
 *
 * POURQUOI PERSONNE N'ÉCRIT UN SVG DE LOGO À LA MAIN. Parce qu'un logo existe en
 * neuf fichiers, que chacun porte les deux mêmes couleurs, et qu'une retouche
 * de la palette obligerait à les reprendre un par un. Au neuvième, l'un des
 * neuf serait oublié : c'est le défaut silencieux, celui qu'aucun test ne voit.
 *
 * Les PNG ne sont pas ici : ils demandent un navigateur, et une barrière de CI
 * ne doit pas en dépendre. Voir `rendus.mjs`.
 *
 * Usage : node packages/brand/scripts/build.mjs
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { COUPES, REPERE, contours, marque, n } from '../geometrie.mjs';
import { couleursDuLogo } from '../couleurs.mjs';

const RACINE = path.resolve(import.meta.dirname, '..', '..', '..');
const GENERE = path.join(RACINE, 'packages/brand/generated');
const PUBLIC_WEB = path.join(RACINE, 'apps/web/public');

const ENTETE = (quoi) =>
  `<!-- ${quoi}\n     GÉNÉRÉ par packages/brand/scripts/build.mjs — ne pas éditer à la main.\n     Géométrie : packages/brand/geometrie.mjs · Couleurs : packages/design-tokens/tokens.json\n     Lettres « OL » : contours de Fraunces (SIL OFL 1.1), voir packages/brand/contours-ol.json. -->`;

/* --------------------------------------------------------------------------
   LES BRIQUES
   -------------------------------------------------------------------------- */

/** Le dessin de la marque : bulle, lettres, sourire. */
function corpsDeLaMarque(coupe, { bulle, surBulle }) {
  const m = marque(coupe);
  const dedans = [
    ...m.contenu.lettres.map(
      (l) => `    <path transform="translate(${n(l.x)} ${n(l.y)}) scale(${n(l.k)})" d="${l.d}" />`,
    ),
    `    <path d="${m.contenu.sourire}" />`,
  ].join('\n');
  const groupe = m.contenu.transformation
    ? `  <g transform="${m.contenu.transformation}" fill="${surBulle}">\n${dedans}\n  </g>`
    : `  <g fill="${surBulle}">\n${dedans}\n  </g>`;
  return `  <path d="${m.bulle}" fill="${bulle}" />\n${groupe}`;
}

/**
 * LA MARQUE EN UN SEUL CONTOUR, lettres et sourire DÉCOUPÉS dans la bulle.
 *
 * `fill-rule="evenodd"` fait tout le travail : un point pris dans le fût d'une
 * lettre traverse deux contours (la bulle, puis la lettre) — nombre pair, donc
 * vide ; un point pris dans le trou du « O » en traverse trois — nombre impair,
 * donc plein, et il montre la couleur de la bulle. C'est ce qui permet à la
 * variante monochrome de n'avoir qu'UNE couleur sans cesser d'être lisible.
 */
function marqueDecoupee(coupe) {
  const m = marque(coupe);
  const e = COUPES[coupe].echelleContenu;
  const c = { x: REPERE.largeur / 2, y: centreY(coupe) };
  // Les contours intérieurs sont déjà exprimés dans le repère maître ; quand la
  // coupe les agrandit, il faut les y ramener nous-mêmes : un `transform` sur un
  // sous-chemin n'existe pas, et c'est le prix d'un contour unique.
  const dedans = [
    ...m.contenu.lettres.map((l) => transposer(l.d, { x: l.x, y: l.y, k: l.k }, e, c)),
    transposer(m.contenu.sourire, { x: 0, y: 0, k: 1 }, e, c),
  ];
  return [m.bulle, ...dedans].join(' ');
}

function centreY(coupe) {
  const k = 284 / contours.police.hauteurCapitale;
  const haut = 529 + contours.lettres.O.bornes.haut * k;
  const bas = 457.5 + 211.5 + COUPES.affiche.trait / 2;
  void coupe;
  return (haut + bas) / 2;
}

/**
 * Applique à la main une translation, une échelle de lettre et l'échelle de la
 * coupe à un chemin SVG. On ne traite que les commandes que ce dessin emploie
 * (`M H V L A Z`, absolues, plus `C`/`Q` au cas où la police en produise) ;
 * toute autre commande fait ÉCHOUER le script au lieu de rendre un chemin faux.
 */
function transposer(d, { x, y, k }, echelle, centre) {
  const sx = (v) => centre.x + (x + v * k - centre.x) * echelle;
  const sy = (v) => centre.y + (y + v * k - centre.y) * echelle;
  const sl = (v) => v * k * echelle;
  const sortie = [];
  const jetons = d.match(/[MLHVCSQTAZmlhvcsqtaz]|-?\d*\.?\d+(?:e-?\d+)?/g) ?? [];
  let i = 0;
  let courantX = 0;
  let courantY = 0;
  // La plume de fontTools écrit les répétitions SANS répéter la lettre
  // (« M a b c d » = un moveto puis un lineto). On tient donc la dernière
  // commande vue, et un `M` répété devient un `L`, comme le veut SVG.
  let precedente = null;
  while (i < jetons.length) {
    let cmd;
    if (/[A-Za-z]/.test(jetons[i])) {
      cmd = jetons[i++];
    } else {
      if (!precedente) throw new Error(`Chemin qui ne commence pas par une commande : ${d}`);
      cmd = precedente === 'M' ? 'L' : precedente;
    }
    precedente = cmd;
    const lire = (combien) => jetons.slice(i, (i += combien)).map(Number);
    switch (cmd) {
      case 'M':
      case 'L': {
        const [a, b] = lire(2);
        courantX = a;
        courantY = b;
        sortie.push(`${cmd} ${n(sx(a))} ${n(sy(b))}`);
        break;
      }
      case 'H': {
        const [a] = lire(1);
        courantX = a;
        sortie.push(`L ${n(sx(a))} ${n(sy(courantY))}`);
        break;
      }
      case 'V': {
        const [b] = lire(1);
        courantY = b;
        sortie.push(`L ${n(sx(courantX))} ${n(sy(b))}`);
        break;
      }
      case 'C': {
        const v = lire(6);
        courantX = v[4];
        courantY = v[5];
        sortie.push(
          `C ${n(sx(v[0]))} ${n(sy(v[1]))} ${n(sx(v[2]))} ${n(sy(v[3]))} ${n(sx(v[4]))} ${n(sy(v[5]))}`,
        );
        break;
      }
      case 'Q': {
        const v = lire(4);
        courantX = v[2];
        courantY = v[3];
        sortie.push(`Q ${n(sx(v[0]))} ${n(sy(v[1]))} ${n(sx(v[2]))} ${n(sy(v[3]))}`);
        break;
      }
      case 'A': {
        const v = lire(7);
        courantX = v[5];
        courantY = v[6];
        sortie.push(
          `A ${n(sl(v[0]))} ${n(sl(v[1]))} ${n(v[2])} ${n(v[3])} ${n(v[4])} ${n(sx(v[5]))} ${n(sy(v[6]))}`,
        );
        break;
      }
      case 'Z':
      case 'z':
        sortie.push('Z');
        break;
      default:
        throw new Error(`Commande SVG non gérée : ${cmd}`);
    }
  }
  return sortie.join(' ');
}

/* --------------------------------------------------------------------------
   LES FICHIERS
   -------------------------------------------------------------------------- */

/** La marque seule, sans fond : ce qu'on pose sur une page. */
function svgMarque(mode, quoi) {
  const couleurs = couleursDuLogo(mode);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${REPERE.largeur} ${REPERE.hauteur}" role="img">
${ENTETE(quoi)}
${corpsDeLaMarque('affiche', couleurs)}
</svg>
`;
}

/** La marque d'une seule encre, qui prend la couleur du texte autour d'elle. */
function svgMonochrome() {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${REPERE.largeur} ${REPERE.hauteur}" role="img">
${ENTETE('Logo Over’learn — variante monochrome (une seule encre)')}
  <path fill="currentColor" fill-rule="evenodd" d="${marqueDecoupee('affiche')}" />
</svg>
`;
}

/**
 * LE SYMBOLE POUR LE WEB — la géométrie seule, aucune couleur.
 *
 * POURQUOI UN MODULE ET NON LE SVG. `apps/web` est du React : pour qu'un
 * lecteur d'écran ne lise pas le nom du produit deux fois, le symbole doit
 * porter `aria-hidden` — et un `<img src="logo-mono.svg">` ne laisse pas
 * décider cela depuis la page. Un `<svg>` écrit dans le composant, lui, oui.
 *
 * Mais écrire le CHEMIN à la main dans `apps/web/components/logo.tsx` créerait
 * une seconde vérité : le jour où la géométrie bouge, le site garderait
 * l'ancien dessin EN SILENCE — exactement le défaut que `build.mjs` existe pour
 * empêcher (voir l'en-tête de ce fichier). Le chemin est donc GÉNÉRÉ ici, et la
 * barrière `scripts/check-logo-tokens.mjs` le recalcule et le compare comme les
 * dix autres fichiers de marque.
 *
 * Le module ne porte AUCUNE couleur, et c'est volontaire : le tracé unique de
 * la coupe monochrome (`fill-rule="evenodd"`, lettres et sourire découpés dans
 * la bulle) prend l'encre du texte autour de lui. C'est la page qui décide de
 * cette encre, avec ses tokens.
 */
function moduleWeb() {
  return `/* Symbole Over’learn pour le web — la géométrie seule, sans couleur.
   GÉNÉRÉ par packages/brand/scripts/build.mjs — ne pas éditer à la main.
   Géométrie : packages/brand/geometrie.mjs
   Lettres « OL » : contours de Fraunces (SIL OFL 1.1), voir packages/brand/contours-ol.json.

   Un seul contour, « evenodd » : les lettres et le sourire sont DÉCOUPÉS dans
   la bulle, donc le symbole n'a qu'une encre, et il la prend du texte autour de
   lui — c'est la page qui pose \`currentColor\` sur le remplissage. */

/** Le repère du dessin, tel que la géométrie le définit. */
export const MARQUE_REPERE = { largeur: ${REPERE.largeur}, hauteur: ${REPERE.hauteur} } as const;

/** La valeur de \`viewBox\` à poser sur le \`<svg>\`. */
export const MARQUE_VIEWBOX = '0 0 ${REPERE.largeur} ${REPERE.hauteur}';

/** Le contour unique de la marque, à poser sur un \`<path>\` en « evenodd ». */
export const MARQUE_TRACE =
  '${marqueDecoupee('affiche')}';
`;
}

/**
 * LA TUILE CARRÉE : une icône d'application ou une favicon.
 *
 * La marque est posée sur un fond plein (`logo.tile`, le papier chaud — jamais
 * du blanc pur, règle dys du projet) et occupe `occupation` du côté. On ne
 * dessine AUCUN angle arrondi : iOS applique son propre masque, Android le
 * sien, et un arrondi dessiné par nous apparaîtrait sous le leur.
 */
function svgTuile(mode, { cote = 1024, occupation = 0.74, fond = true, quoi }) {
  const couleurs = couleursDuLogo(mode);
  const k = (cote * occupation) / REPERE.hauteur;
  const x = (cote - REPERE.largeur * k) / 2;
  const y = (cote - REPERE.hauteur * k) / 2;
  const tuile = fond
    ? `  <rect width="${cote}" height="${cote}" fill="${couleurs.tuile}" />\n`
    : '';
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${cote} ${cote}" width="${cote}" height="${cote}" role="img">
${ENTETE(quoi)}
${tuile}  <g transform="translate(${n(x)} ${n(y)}) scale(${n(k)})">
${corpsDeLaMarque('icone', couleurs)}
  </g>
</svg>
`;
}

/**
 * ANDROID — ICÔNE ADAPTATIVE. 108 dp, dont seuls les 72 dp centraux sont
 * garantis visibles, et dont TOUS les masques (cercle, carré arrondi, goutte)
 * tiennent dans un cercle de 66 dp. La marque entière — pointe comprise — entre
 * donc dans ce cercle de 66 : sa boîte de 1000 × 1010 y est INSCRITE, c'est-à-
 * dire que sa DIAGONALE vaut 66. C'est le calcul exact, pas une marge au juger,
 * et c'est ce qui empêche la pointe d'être rognée sur un téléphone Samsung.
 */
const ANDROID = { viewport: 108, cercleSur: 66 };

function echelleAndroid() {
  const diagonale = Math.hypot(REPERE.largeur, REPERE.hauteur);
  return ANDROID.cercleSur / diagonale;
}

function svgAndroidPremierPlan(mode) {
  const couleurs = couleursDuLogo(mode);
  const k = echelleAndroid();
  const x = (ANDROID.viewport - REPERE.largeur * k) / 2;
  const y = (ANDROID.viewport - REPERE.hauteur * k) / 2;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${ANDROID.viewport} ${ANDROID.viewport}" width="${ANDROID.viewport}" height="${ANDROID.viewport}" role="img">
${ENTETE('Icône adaptative Android — premier plan (zone sûre : cercle de 66 dp)')}
  <g transform="translate(${n(x)} ${n(y)}) scale(${n(k)})">
${corpsDeLaMarque('icone', couleurs)}
  </g>
</svg>
`;
}

function svgAndroidArrierePlan(mode) {
  const couleurs = couleursDuLogo(mode);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${ANDROID.viewport} ${ANDROID.viewport}" width="${ANDROID.viewport}" height="${ANDROID.viewport}" role="img">
${ENTETE('Icône adaptative Android — arrière-plan (plein bord, aucun motif)')}
  <rect width="${ANDROID.viewport}" height="${ANDROID.viewport}" fill="${couleurs.tuile}" />
</svg>
`;
}

/** Le même premier plan, en dessin vectoriel Android. */
function vectorDrawablePremierPlan() {
  const k = echelleAndroid();
  const x = (ANDROID.viewport - REPERE.largeur * k) / 2;
  const y = (ANDROID.viewport - REPERE.hauteur * k) / 2;
  const couleurs = couleursDuLogo('light');
  const m = marque('icone');
  const chemins = [
    `      <path android:fillColor="${couleurs.bulle}" android:pathData="${m.bulle}" />`,
    ...m.contenu.lettres.map(
      (l) =>
        `      <group android:translateX="${n(l.x)}" android:translateY="${n(l.y)}" android:scaleX="${n(l.k)}" android:scaleY="${n(l.k)}">\n` +
        `        <path android:fillColor="${couleurs.surBulle}" android:pathData="${l.d}" />\n` +
        `      </group>`,
    ),
    `      <path android:fillColor="${couleurs.surBulle}" android:pathData="${m.contenu.sourire}" />`,
  ].join('\n');
  const e = COUPES.icone.echelleContenu;
  const c = { x: REPERE.largeur / 2, y: centreY('icone') };
  return `<?xml version="1.0" encoding="utf-8"?>
<!-- GÉNÉRÉ par packages/brand/scripts/build.mjs — ne pas éditer à la main. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
  <group android:translateX="${n(x)}" android:translateY="${n(y)}" android:scaleX="${n(k)}" android:scaleY="${n(k)}">
    <group android:pivotX="${n(c.x)}" android:pivotY="${n(c.y)}" android:scaleX="1" android:scaleY="1">
${chemins}
    </group>
  </group>
</vector>
`.replace(
    'android:pivotX="' +
      n(c.x) +
      '" android:pivotY="' +
      n(c.y) +
      '" android:scaleX="1" android:scaleY="1"',
    'android:pivotX="' +
      n(c.x) +
      '" android:pivotY="' +
      n(c.y) +
      '" android:scaleX="' +
      n(e) +
      '" android:scaleY="' +
      n(e) +
      '"',
  );
}

function vectorDrawableArrierePlan() {
  const couleurs = couleursDuLogo('light');
  return `<?xml version="1.0" encoding="utf-8"?>
<!-- GÉNÉRÉ par packages/brand/scripts/build.mjs — ne pas éditer à la main. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
  <path android:fillColor="${couleurs.tuile}" android:pathData="M0,0 H108 V108 H0 Z" />
</vector>
`;
}

/**
 * Icône thématique d'Android 13 : une seule encre, posée par le système.
 *
 * `fillColor` porte l'encre du logo (`logo.on-bubble`) et NON du blanc écrit en
 * dur : Android 13 remplace cette couleur par la teinte du thème de l'écran
 * d'accueil, donc la valeur ne s'affiche jamais telle quelle — mais une couleur
 * en dur reste une couleur en dur, et ce dépôt n'en accepte aucune.
 */
function vectorDrawableMonochrome() {
  const encre = couleursDuLogo('light').surBulle;
  const k = echelleAndroid();
  const x = (ANDROID.viewport - REPERE.largeur * k) / 2;
  const y = (ANDROID.viewport - REPERE.hauteur * k) / 2;
  return `<?xml version="1.0" encoding="utf-8"?>
<!-- GÉNÉRÉ par packages/brand/scripts/build.mjs — ne pas éditer à la main. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
  <group android:translateX="${n(x)}" android:translateY="${n(y)}" android:scaleX="${n(k)}" android:scaleY="${n(k)}">
    <path android:fillColor="${encre}" android:fillType="evenOdd" android:pathData="${marqueDecoupee('icone')}" />
  </group>
</vector>
`;
}

/* --------------------------------------------------------------------------
   ÉCRITURE
   -------------------------------------------------------------------------- */

export function fichiersDuLogo() {
  return [
    [
      path.join(GENERE, 'logo.svg'),
      svgMarque('light', 'Logo Over’learn — « la bulle qui parle », thème clair'),
    ],
    [
      path.join(GENERE, 'logo-sombre.svg'),
      svgMarque('dark', 'Logo Over’learn — « la bulle qui parle », thème sombre'),
    ],
    [path.join(GENERE, 'logo-mono.svg'), svgMonochrome()],
    [path.join(GENERE, 'web/marque.ts'), moduleWeb()],
    [
      path.join(GENERE, 'icone.svg'),
      svgTuile('light', { quoi: 'Icône d’application — coupe compacte, thème clair' }),
    ],
    [
      path.join(GENERE, 'icone-sombre.svg'),
      svgTuile('dark', { quoi: 'Icône d’application — coupe compacte, thème sombre' }),
    ],
    [path.join(GENERE, 'android/ic_launcher_foreground.svg'), svgAndroidPremierPlan('light')],
    [path.join(GENERE, 'android/ic_launcher_background.svg'), svgAndroidArrierePlan('light')],
    [path.join(GENERE, 'android/ic_launcher_foreground.xml'), vectorDrawablePremierPlan()],
    [path.join(GENERE, 'android/ic_launcher_background.xml'), vectorDrawableArrierePlan()],
    [path.join(GENERE, 'android/ic_launcher_monochrome.xml'), vectorDrawableMonochrome()],
    [
      path.join(PUBLIC_WEB, 'favicon.svg'),
      svgTuile('light', {
        cote: 1024,
        occupation: 0.92,
        fond: false,
        quoi: 'Favicon Over’learn — coupe compacte, sans fond (la bulle porte le sien)',
      }),
    ],
  ];
}

/**
 * Lancé à la main, le script écrit. IMPORTÉ, il ne fait rien : la barrière
 * `scripts/check-logo-tokens.mjs` a besoin de CALCULER les fichiers attendus
 * sans toucher au disque — sinon elle les régénérerait avant de les comparer et
 * ne pourrait jamais échouer.
 */
if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) {
  const fichiers = fichiersDuLogo();
  for (const [chemin, contenu] of fichiers) {
    mkdirSync(path.dirname(chemin), { recursive: true });
    writeFileSync(chemin, contenu);
    console.log(`écrit  ${path.relative(RACINE, chemin)}`);
  }
  console.log(
    `\n${fichiers.length} fichiers, couleurs lues dans packages/design-tokens/tokens.json.`,
  );
}
