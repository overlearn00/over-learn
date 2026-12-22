#!/usr/bin/env node
/**
 * LES IMAGES MATRICIELLES ET LES PREUVES — ce que seul un navigateur sait faire.
 *
 * Séparé de `build.mjs` parce que les deux n'ont pas le même coût : un SVG
 * s'écrit sans rien, un PNG demande Chromium. La barrière de CI ne lance que
 * `build.mjs` ; ce script-ci se lance à la main quand le dessin bouge.
 *
 * Chromium vient du cache de Playwright, déjà sur la machine pour les tests du
 * web (même façon de faire que `scripts/ios-icones.mjs`). Rien n'est téléchargé,
 * rien ne part chez un tiers : aucun service d'image, aucune police distante.
 *
 * Il produit DEUX familles de fichiers, et la distinction compte :
 *  - des LIVRABLES (icône iOS, favicon, icônes web), versionnés ;
 *  - des PREUVES (planche de contrôle, masques Android), versionnées aussi,
 *    parce qu'une preuve qu'il faut relancer pour la voir n'en est pas une.
 *
 * Usage : node packages/brand/scripts/rendus.mjs
 */
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { chromium } from 'playwright';
import { avecCanalAlpha, ico, sansCanalAlpha, typeDeCouleur } from './png.mjs';
import { couleursDuLogo, palette } from '../couleurs.mjs';

const RACINE = path.resolve(import.meta.dirname, '..', '..', '..');
const GENERE = path.join(RACINE, 'packages/brand/generated');
const PUBLIC_WEB = path.join(RACINE, 'apps/web/public');
const PREUVES = path.join(RACINE, 'docs/design/preuves');

const lire = (p) => readFileSync(path.join(RACINE, p), 'utf8');

function chromiumInstalle() {
  const cache =
    process.env.PLAYWRIGHT_BROWSERS_PATH ||
    path.join(process.env.HOME ?? '', 'Library/Caches/ms-playwright');
  let dossiers = [];
  try {
    dossiers = readdirSync(cache).filter((nom) => nom.startsWith('chromium-'));
  } catch {
    return undefined;
  }
  for (const dossier of dossiers.sort().reverse()) {
    for (const candidat of [
      'chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing',
      'chrome-mac/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing',
      'chrome-linux/chrome',
    ]) {
      const complet = path.join(cache, dossier, candidat);
      if (existsSync(complet)) return complet;
    }
  }
  return undefined;
}

const clair = couleursDuLogo('light');
const sombre = couleursDuLogo('dark');

const navigateur = await chromium.launch(
  (() => {
    const exe = chromiumInstalle();
    return exe ? { executablePath: exe } : {};
  })(),
);

/** Rend un fragment HTML dans un carré de `cote` pixels. */
async function rendre(
  html,
  cote,
  { fond = 'transparent', hauteur = cote, pleinePage = false } = {},
) {
  const page = await navigateur.newPage({
    viewport: { width: cote, height: hauteur },
    deviceScaleFactor: 1,
  });
  await page.setContent(
    `<!doctype html><meta charset="utf-8"><body style="margin:0;width:${cote}px;${pleinePage ? '' : `height:${hauteur}px;`}background:${fond}">${html}</body>`,
  );
  const image = await page.screenshot({
    omitBackground: fond === 'transparent',
    fullPage: pleinePage,
  });
  await page.close();
  return image;
}

const svgA = (fichier, cote) =>
  lire(fichier)
    .replace(/width="\d+" height="\d+"/, `width="${cote}" height="${cote}"`)
    .replace('<svg ', `<svg width="${cote}" height="${cote}" `);

const ecrits = [];
function ecrire(chemin, contenu) {
  mkdirSync(path.dirname(chemin), { recursive: true });
  writeFileSync(chemin, contenu);
  ecrits.push(`${path.relative(RACINE, chemin)} (${(contenu.length / 1024).toFixed(1)} Ko)`);
}

/* ------------------------------------------- ce dont les deux sections vivent */

/**
 * LES COULEURS VIENNENT DES MÊMES TOKENS QUE LE LOGO, pour les livrables comme
 * pour les preuves. Une planche rendue sur un gris inventé mentirait sur le
 * fond réel du produit — et un graphique de présentation posé sur une couleur
 * inventée mentirait à un magasin, ce qui est pire.
 */
const P = { light: palette('light'), dark: palette('dark') };

const LOGO_CLAIR = 'packages/brand/generated/logo.svg';
const LOGO_SOMBRE = 'packages/brand/generated/logo-sombre.svg';
const TUILE = 'packages/brand/generated/icone.svg';
const FAVICON = 'apps/web/public/favicon.svg';

/* ---------------------------------------------------------------- livrables */

// iOS : 1024 × 1024, OPAQUE, sans canal alpha, sans angles arrondis.
const ios = sansCanalAlpha(await rendre(svgA('packages/brand/generated/icone.svg', 1024), 1024));
if (typeDeCouleur(ios) !== 2) throw new Error('L’icône iOS porte encore un canal alpha.');
ecrire(path.join(GENERE, 'ios/AppIcon-1024.png'), ios);

/**
 * GOOGLE PLAY — L'ICÔNE DE LA FICHE, 512 × 512.
 *
 * Ce n'est PAS l'icône de lancement : celle-là est adaptative, vit en trois
 * couches XML sous `generated/android/`, et c'est le téléphone qui la masque.
 * Celle-ci est l'image que la fiche du magasin montre, et Google la veut
 * plate, carrée et rendue d'avance — il n'y a pas de masque à appliquer, donc
 * c'est la TUILE qu'on envoie, fond compris, exactement comme pour iOS.
 *
 * Google exige « 32-bit PNG (with alpha) », au contraire d'Apple qui le
 * REFUSE : on ne passe donc pas par `sansCanalAlpha` ici, et le canal est
 * vérifié présent plutôt que supposé. La tuile est opaque de toute façon —
 * le canal existe, il vaut 255 partout.
 */
const play = avecCanalAlpha(await rendre(svgA(TUILE, 512), 512));
if (typeDeCouleur(play) !== 6) {
  throw new Error(
    'L’icône Play doit être un PNG 32 bits (type couleur 6) : Google refuse le reste.',
  );
}
if (play.length > 1024 * 1024) {
  throw new Error(
    `L’icône Play pèse ${(play.length / 1024).toFixed(0)} Ko : Google plafonne à 1024 Ko.`,
  );
}
ecrire(path.join(GENERE, 'play/icone-512.png'), play);

// Web : tuiles opaques pour l'écran d'accueil, favicon en plusieurs tailles.
for (const [nom, cote] of [
  ['apple-touch-icon.png', 180],
  ['icon-192.png', 192],
  ['icon-512.png', 512],
]) {
  ecrire(
    path.join(PUBLIC_WEB, nom),
    await rendre(svgA('packages/brand/generated/icone.svg', cote), cote),
  );
}

const tailles = [16, 32, 48];
const vignettes = [];
for (const taille of tailles) {
  vignettes.push({
    taille,
    png: await rendre(svgA('apps/web/public/favicon.svg', taille), taille),
  });
}
ecrire(path.join(PUBLIC_WEB, 'favicon.ico'), ico(vignettes));

/**
 * GOOGLE PLAY — LE GRAPHIQUE DE PRÉSENTATION, 1024 × 500.
 *
 * Google l'exige pour publier une fiche : « You must provide a feature graphic
 * to publish your store listing » (page d'aide 9866151, consultée le
 * 2026-12-22). Il n'a pas d'équivalent côté Apple, et c'est la seule pièce de
 * la vitrine qui ne soit ni une icône ni une capture — donc la seule qu'on
 * pourrait être tenté de dessiner à la main. Elle est engendrée, comme le
 * reste.
 *
 * CE QU'IL NE PORTE PAS, ET POURQUOI :
 *  - pas de cadre de téléphone, pas de badge de magasin, pas de capture
 *    d'écran miniature — les trois sont « highly recommended against » par la
 *    même page ;
 *  - pas de blanc pur, pas de noir, pas de gris foncé — même page. Le fond est
 *    l'indigo de la charte (`surface.inverse`), qui n'est aucun des trois ;
 *  - aucune promesse de niveau ni de résultat scolaire. Le texte de la fiche
 *    se discute dans `docs/fiches-magasins.md` ; cette image n'en avance rien.
 *
 * LA BULLE EST EN COULEUR ICI, et ce n'est pas une entorse à l'ADR 0085 : cet
 * ADR réserve le symbole monochrome à l'INTERFACE, là où un bouton corail lui
 * disputerait l'œil. Une vitrine de magasin n'a pas de bouton — c'est
 * exactement le cas que l'ADR nomme (« favicon, icônes d'application,
 * documents »).
 *
 * LA LIGNE SOUS LE NOM EST UNE PROPOSITION, PAS UNE DÉCISION. Aïda et Ibrahima
 * la tranchent ; la changer, c'est changer `BASELINE` ci-dessous et relancer
 * `pnpm --filter @over-learn/brand rendus`.
 */
const BASELINE = 'Lire, comprendre, s’entraîner.';

// LES DEUX POLICES SONT EMBARQUÉES EN BASE64, et pas appelées par leur nom.
// Chromium ne connaît ni Fraunces ni Lexend : sans `@font-face`, il rendrait
// la phrase dans une police système, et le graphique de présentation du
// magasin serait la seule pièce de la marque à ne pas porter sa typographie.
// Les fichiers sont ceux du site (`apps/web/app/fonts/`), auto-hébergés :
// aucun CDN, rien qui parte chez un tiers (règle du projet).
const police64 = (fichier) =>
  readFileSync(path.join(RACINE, 'apps/web/app/fonts', fichier)).toString('base64');

const FACES = `
  @font-face { font-family: 'Fraunces'; font-weight: 400 700;
    src: url(data:font/woff2;base64,${police64('fraunces-400-700-latin.woff2')}) format('woff2'); }
  @font-face { font-family: 'Lexend'; font-weight: 400 700;
    src: url(data:font/woff2;base64,${police64('lexend-400-700-latin.woff2')}) format('woff2'); }
`;

/**
 * LA MARGE DE 88 PX N'EST PAS DU GOÛT : Google recadre ce graphique selon la
 * surface où il l'affiche (« keep key elements away from cutoff zones », même
 * page d'aide). Tout ce qui compte tient donc dans le rectangle intérieur, et
 * les bords ne portent que du fond.
 */
const presentation = `
<style>${FACES}</style>
<div style="width:1024px;height:500px;box-sizing:border-box;padding:88px;
            background:${P.light['surface.inverse']};
            display:flex;align-items:center;gap:56px">
  <div style="flex:0 0 auto;width:232px;height:232px;display:flex;align-items:center;justify-content:center">
    ${svgA(TUILE, 232)}
  </div>
  <div style="flex:1 1 auto;min-width:0">
    <div style="font:700 72px/1.1 'Fraunces',serif;color:${P.light['text.on-inverse']};
                letter-spacing:-0.5px">Over’learn</div>
    <div style="margin-top:18px;font:400 30px/1.6 'Lexend',sans-serif;
                color:${P.light['text.on-inverse']};opacity:.88">${BASELINE}</div>
  </div>
</div>`;

// 24 BITS, SANS CANAL ALPHA : « JPEG or 24-bit PNG (no alpha) » exige l'inverse
// de l'icône juste au-dessus. Les deux contraintes de Google se contredisent
// d'un fichier à l'autre, et c'est précisément pourquoi chacune est vérifiée
// ici plutôt que relue sur la page d'aide le soir du dépôt.
const vitrine = sansCanalAlpha(
  await rendre(presentation, 1024, {
    fond: P.light['surface.inverse'],
    hauteur: 500,
  }),
);
if (typeDeCouleur(vitrine) !== 2) {
  throw new Error('Le graphique de présentation porte encore un canal alpha : Google le refuse.');
}
ecrire(path.join(GENERE, 'play/graphique-de-presentation.png'), vitrine);

/* ------------------------------------------------------------------ preuves */

const police = 'ui-sans-serif,system-ui,sans-serif';

const titre = (texte, encre, taille = 19) =>
  `<h2 style="margin:0 0 6px;font:700 ${taille}px/1.3 ${police};color:${encre}">${texte}</h2>`;
const note = (texte, encre) =>
  `<p style="margin:8px 0 0;font:400 13px/1.55 ${police};color:${encre};opacity:.72">${texte}</p>`;

/**
 * LA PLANCHE DE CONTRÔLE : cinq tailles, deux fonds, et la vérité sur la taille
 * où le logo cesse de tenir. Elle n'est pas là pour faire joli — elle est là
 * pour qu'Aïda VOIE à quel moment le sourire s'efface, et pour que personne
 * n'ait à le croire sur parole.
 */
const TAILLES = [1024, 128, 64, 32, 16];

function vignette(fichier, cote, fondCase, encre, { cadre = false } = {}) {
  const affiche = Math.min(cote, 180);
  return `<figure style="margin:0;display:flex;flex-direction:column;align-items:center;gap:10px;width:206px">
    <div style="height:190px;display:flex;align-items:center;justify-content:center">
      <div style="width:${affiche}px;height:${affiche}px;display:flex;align-items:center;justify-content:center;background:${fondCase};${cadre ? `box-shadow:0 0 0 1px ${encre}33;` : ''}">
        ${svgA(fichier, affiche)}
      </div>
    </div>
    <figcaption style="font:500 13px/1 ${police};color:${encre}">${cote} px${cote !== affiche ? ` <span style="opacity:.55">(montré à ${affiche})</span>` : ''}</figcaption>
  </figure>`;
}

function bande(entete, lignes, fond) {
  return `<section style="padding:26px 30px 28px;background:${fond}">
    ${entete}
    <div style="display:flex;gap:0;align-items:flex-end;margin-top:14px">${lignes}</div>
  </section>`;
}

const planche = `
<div style="width:1180px;font-family:${police}">
  <header style="padding:28px 30px 4px;background:${P.light['surface.page']}">
    <h1 style="margin:0;font:700 21px/1.3 ${police};color:${P.light['text.primary']}">Over’learn — planche de contrôle du logo « la bulle qui parle »</h1>
    ${note('Chaque vignette est le fichier SVG livré, rendu à la taille annoncée. Au-delà de 180 px l’image est réduite pour tenir dans la planche ; en dessous, elle est à l’échelle réelle — c’est là que se joue la lisibilité.', P.light['text.primary'])}
  </header>

  ${bande(
    titre(
      '1 · Le logo sur le papier chaud du projet (<code>surface.page</code>, jamais du blanc pur)',
      P.light['text.primary'],
      15,
    ),
    TAILLES.map((t) =>
      vignette(LOGO_CLAIR, t, P.light['surface.page'], P.light['text.primary']),
    ).join(''),
    P.light['surface.page'],
  )}

  ${bande(
    titre(
      '2 · Le même logo, variante sombre, sur le fond du mode sombre',
      P.dark['text.primary'],
      15,
    ),
    TAILLES.map((t) =>
      vignette(LOGO_SOMBRE, t, P.dark['surface.page'], P.dark['text.primary']),
    ).join(''),
    P.dark['surface.page'],
  )}

  ${bande(
    titre(
      '3 · La tuile d’icône telle qu’elle part sur iOS et sur le web (fond compris, angles non arrondis)',
      P.light['text.primary'],
      15,
    ),
    TAILLES.map((t) =>
      vignette(TUILE, t, 'transparent', P.light['text.primary'], { cadre: true }),
    ).join(''),
    P.light['surface.sunken'],
  )}

  <section style="padding:26px 30px 30px;background:${P.light['surface.page']}">
    ${titre('4 · Ce que la coupe « icône » change — et pourquoi elle existe', P.light['text.primary'], 15)}
    ${note('À gauche le logo tel quel, à droite la coupe « icône » : sourire épaissi (34 → 50 millièmes) et bloc « OL + sourire » agrandi de 12 %. À 32 px et en dessous, c’est la seule différence qui laisse encore voir une bouche.', P.light['text.primary'])}
    <div style="display:flex;gap:40px;margin-top:16px">
      ${[64, 32, 16]
        .map(
          (t) => `<div style="display:flex;flex-direction:column;align-items:center;gap:10px">
            <div style="display:flex;gap:18px;align-items:center;height:72px">
              <div style="width:${t}px;height:${t}px">${svgA(LOGO_CLAIR, t)}</div>
              <div style="width:${t}px;height:${t}px">${svgA(FAVICON, t)}</div>
            </div>
            <div style="font:500 13px/1 ${police};color:${P.light['text.primary']}">${t} px <span style="opacity:.55">— logo / coupe icône</span></div>
          </div>`,
        )
        .join('')}
    </div>
  </section>
</div>`;

ecrire(
  path.join(PREUVES, 'planche-controle.png'),
  await rendre(planche, 1180, { fond: P.light['surface.page'], hauteur: 10, pleinePage: true }),
);

/**
 * LES TROIS MASQUES D'ANDROID. Le système choisit, pas nous : un Pixel masque en
 * cercle, un Samsung en « goutte », un autre en carré arrondi. Les trois sont
 * posés sur un papier peint INDIGO (`surface.inverse`) — sans quoi le fond de
 * l'icône, qui est le papier chaud, se confondrait avec la page et on ne
 * verrait pas la forme découpée, c'est-à-dire précisément ce qu'on veut voir.
 */
const GOUTTE =
  'M 54 0 C 83.8 0 108 24.2 108 54 L 108 108 L 54 108 C 24.2 108 0 83.8 0 54 C 0 24.2 24.2 0 54 0 Z';
const MASQUES = [
  { nom: 'Cercle', d: 'M 54 2 A 52 52 0 1 1 53.9 2 Z' },
  {
    nom: 'Carré arrondi',
    d: 'M 24 2 H 84 A 22 22 0 0 1 106 24 V 84 A 22 22 0 0 1 84 106 H 24 A 22 22 0 0 1 2 84 V 24 A 22 22 0 0 1 24 2 Z',
  },
  { nom: 'Goutte', d: GOUTTE },
];

const nettoyer = (svg) =>
  svg
    .replace(/<\?xml[^>]*\?>/, '')
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/^[\s\S]*?<svg[^>]*>/, '')
    .replace(/<\/svg>\s*$/, '');

const fondAndroid = nettoyer(lire('packages/brand/generated/android/ic_launcher_background.svg'));
const premierAndroid = nettoyer(
  lire('packages/brand/generated/android/ic_launcher_foreground.svg'),
);

function tuileMasquee(masque, index, { zoneSure = false } = {}) {
  const id = `masque-${index}`;
  return `<figure style="margin:0;display:flex;flex-direction:column;align-items:center;gap:12px">
    <svg width="190" height="190" viewBox="0 0 108 108" xmlns="http://www.w3.org/2000/svg">
      <defs><clipPath id="${id}"><path d="${masque.d}" /></clipPath></defs>
      <g clip-path="url(#${id})">${fondAndroid}${premierAndroid}</g>
      ${zoneSure ? `<circle cx="54" cy="54" r="33" fill="none" stroke="${P.light['feedback.warning.solid']}" stroke-width="0.8" stroke-dasharray="2.5 2" />` : ''}
    </svg>
    <figcaption style="font:500 13px/1 ${police};color:${P.dark['text.primary']}">${masque.nom}</figcaption>
  </figure>`;
}

const android = `
<div style="width:980px;font-family:${police};background:${P.light['surface.inverse']}">
  <header style="padding:28px 32px 4px">
    <h1 style="margin:0;font:700 19px/1.3 ${police};color:${P.dark['text.primary']}">Icône adaptative Android — les trois masques du système</h1>
    ${note('Même couple <code>ic_launcher_background</code> / <code>ic_launcher_foreground</code> (108 dp), posé sur un papier peint indigo pour qu’on voie la découpe. La marque entière — pointe comprise — est inscrite dans le cercle de 66 dp, le plus petit que les trois masques laissent voir.', P.dark['text.primary'])}
  </header>
  <section style="padding:24px 32px 10px;display:flex;gap:44px;justify-content:center">
    ${MASQUES.map((m, i) => tuileMasquee(m, i)).join('')}
  </section>
  <section style="padding:10px 32px 32px">
    <h2 style="margin:0 0 16px;font:700 14px/1.2 ${police};color:${P.dark['text.primary']}">La zone sûre, montrée — cercle or : 66 dp</h2>
    <div style="display:flex;gap:44px;justify-content:center">
      ${MASQUES.map((m, i) => tuileMasquee(m, i + 10, { zoneSure: true })).join('')}
    </div>
  </section>
</div>`;

ecrire(
  path.join(PREUVES, 'android-masques.png'),
  await rendre(android, 980, { fond: P.light['surface.inverse'], hauteur: 10, pleinePage: true }),
);

await navigateur.close();
console.log(ecrits.map((e) => `écrit  ${e}`).join('\n'));
console.log(`\n${ecrits.length} fichiers.`);
