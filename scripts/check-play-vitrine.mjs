#!/usr/bin/env node
/**
 * BARRIÈRE : les visuels de la fiche Google Play tiennent-ils les exigences de
 * Google, mesurées plutôt que crues ?
 *
 * POURQUOI ELLE EXISTE. Les exigences de Google sont courtes, nombreuses, et
 * **elles se contredisent d'un fichier à l'autre** : l'icône de la fiche veut
 * un PNG 32 bits AVEC canal alpha, le graphique de présentation et les
 * captures le REFUSENT. Apple, sur son icône, refuse l'inverse. Personne ne
 * retient cela de tête, et c'est exactement le genre de détail qu'on découvre
 * le soir du dépôt, devant un formulaire qui dit « non » sans dire pourquoi.
 *
 * Les valeurs contrôlées ici viennent de la page d'aide « Add preview assets
 * to showcase your app » (support.google.com/googleplay/android-developer/
 * answer/9866151), consultée le 2026-12-22. Si Google les change, c'est ce
 * fichier qu'il faut reprendre — et il échouera, ce qui est le but.
 *
 * ELLE PEUT ÉCHOUER, et c'est tout son intérêt. Pour la voir rouge :
 *
 *     # 1. priver l'icône de son canal alpha
 *     node -e "const{sansCanalAlpha}=await import('./packages/brand/scripts/png.mjs');\
 *       const f='packages/brand/generated/play/icone-512.png';\
 *       require('fs').writeFileSync(f,sansCanalAlpha(require('fs').readFileSync(f)))"
 *
 *     # 2. poser une capture au mauvais rapport dans le dossier de vitrine
 *     cp docs/screens/android/a6/a6-progres-clair.png docs/screens/android/a7-store/
 *
 * CE QU'ELLE NE CONTRÔLE PAS, ET QUI RESTE À L'ŒIL D'AÏDA : ce que les images
 * MONTRENT. Une capture au bon format peut montrer un écran vide, et aucune
 * mesure d'octets ne le dira.
 */
import { readFileSync, existsSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';

const VITRINE = 'packages/brand/generated/play';
const CAPTURES = 'docs/screens/android/a7-store';

/**
 * L'EN-TÊTE D'UN PNG, LU PLUTÔT QUE DEVINÉ D'APRÈS LE NOM DU FICHIER.
 *
 * `IHDR` est, par la norme, le PREMIER morceau après la signature de 8 octets :
 * ses champs sont donc à des positions fixes. On ne déroule pas le fichier.
 */
function enTete(fichier) {
  const octets = readFileSync(fichier);
  const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  if (octets.length < 26 || !octets.subarray(0, 8).equals(signature)) {
    return { erreur: "ce fichier n'est pas un PNG." };
  }
  if (octets.subarray(12, 16).toString('latin1') !== 'IHDR') {
    return { erreur: 'PNG sans IHDR en tête.' };
  }
  return {
    largeur: octets.readUInt32BE(16),
    hauteur: octets.readUInt32BE(20),
    profondeur: octets[24],
    typeCouleur: octets[25],
    poids: octets.length,
  };
}

const ko = (o) => `${(o / 1024).toFixed(0)} Ko`;
const fautes = [];

function controler(relatif, attendu) {
  if (!existsSync(relatif)) {
    fautes.push(
      `${relatif} manque.\n` +
        `    Il est ENGENDRÉ, pas dessiné : « pnpm --filter @over-learn/brand rendus ».`,
    );
    return;
  }
  const t = enTete(relatif);
  if (t.erreur) {
    fautes.push(`${relatif} : ${t.erreur}`);
    return;
  }
  if (t.largeur !== attendu.largeur || t.hauteur !== attendu.hauteur) {
    fautes.push(
      `${relatif} mesure ${t.largeur} × ${t.hauteur}.\n` +
        `    Google exige ${attendu.largeur} × ${attendu.hauteur}, au pixel près.`,
    );
  }
  if (t.typeCouleur !== attendu.typeCouleur) {
    const dit = (n) =>
      n === 6 ? 'RGBA (32 bits, avec alpha)' : n === 2 ? 'RVB (24 bits, sans alpha)' : `type ${n}`;
    fautes.push(
      `${relatif} est en ${dit(t.typeCouleur)}, attendu ${dit(attendu.typeCouleur)}.\n` +
        `    ${attendu.pourquoi}`,
    );
  }
  if (attendu.poidsMax && t.poids > attendu.poidsMax) {
    fautes.push(`${relatif} pèse ${ko(t.poids)} : Google plafonne à ${ko(attendu.poidsMax)}.`);
  }
}

/* ------------------------------------------------- les deux pièces engendrées */

controler(path.join(VITRINE, 'icone-512.png'), {
  largeur: 512,
  hauteur: 512,
  typeCouleur: 6,
  poidsMax: 1024 * 1024,
  pourquoi:
    'Google écrit « 32-bit PNG (with alpha) » pour l’icône de la fiche — ' +
    'l’exact contraire de ce qu’Apple exige de la sienne.',
});

controler(path.join(VITRINE, 'graphique-de-presentation.png'), {
  largeur: 1024,
  hauteur: 500,
  typeCouleur: 2,
  pourquoi: 'Google écrit « JPEG or 24-bit PNG (no alpha) » pour le graphique de présentation.',
});

/* ------------------------------------------------------- les captures, s'il y en a */

/**
 * LE DOSSIER PEUT ÊTRE VIDE, ET CE N'EST PAS UNE FAUTE — tant qu'il l'est.
 *
 * Les captures de vitrine sont prises par un émulateur en CI (lot `a7-store`
 * de `.github/workflows/captures-android.yml`), téléchargées en artefact, puis
 * commitées à la main par pull request. Entre le document et les images il y a
 * donc un délai, et une barrière qui exigerait les images tout de suite
 * bloquerait le document qui explique comment les prendre.
 *
 * Mais dès qu'une image est là, elle est mesurée. Une capture au mauvais
 * format qui dort six semaines dans le dépôt se découvrirait au dépôt.
 */
if (existsSync(CAPTURES)) {
  const images = readdirSync(CAPTURES)
    .filter((n) => n.toLowerCase().endsWith('.png'))
    .sort();

  const intrus = readdirSync(CAPTURES).filter((n) => !n.toLowerCase().endsWith('.png'));
  if (intrus.length) {
    fautes.push(
      `${CAPTURES} contient autre chose que des captures : ${intrus.join(', ')}.\n` +
        `    Ce dossier part dans une fiche publique : rien d'autre n'y a sa place.`,
    );
  }

  /**
   * SEULES LES « fiche-N » SONT DES IMAGES DE VITRINE, et cette règle a été
   * écrite APRÈS avoir vu le contraire arriver.
   *
   * Le parcours de recette prend deux sortes de captures : celles d'un lot
   * (`capturer_du_lot`), et celles qu'il prend QUEL QUE SOIT le lot — les
   * clichés d'échec, et quelques écrans qu'un lot voisin réclame. Les secondes
   * tombent donc aussi dans le dossier du lot `a7-store`.
   *
   * La première exécution réelle (run 50934229098, 2026-12-22) en a déposé
   * quatre à côté des neuf vraies : une reprise de lecteur, un avatar, un
   * verrou refusé, et un cliché d'échec nommé
   * `a7-store-echec-licence-atkinsonhyperlegible.png`. Commitées sans
   * regarder, elles seraient parties dans une fiche publique — dont une qui
   * porte le mot « echec » dans son nom.
   *
   * On ne corrige pas cela dans le script de recette : un cliché d'échec DOIT
   * continuer d'être pris, c'est à cela qu'il sert. On le corrige ici, à
   * l'entrée du dossier qui part chez Google.
   */
  const horsVitrine = images.filter((n) => !/-fiche-\d/.test(n));
  if (horsVitrine.length) {
    fautes.push(
      `${CAPTURES} porte ${horsVitrine.length} image(s) qui ne sont pas de la vitrine :\n` +
        horsVitrine.map((n) => `      ${n}`).join('\n') +
        `\n    Le parcours de recette prend aussi des clichés d'échec et des écrans\n` +
        `    d'autres lots. Seules les « fiche-N » se téléversent : écarte le reste.`,
    );
  }

  if (images.length > 8) {
    fautes.push(
      `${CAPTURES} porte ${images.length} captures : Google en accepte 8 au plus par type d'appareil.`,
    );
  }
  if (images.length === 1) {
    fautes.push(
      `${CAPTURES} ne porte qu'une capture : Google en exige au moins 2 pour un téléphone.`,
    );
  }

  for (const nom of images) {
    const relatif = path.join(CAPTURES, nom);
    const t = enTete(relatif);
    if (t.erreur) {
      fautes.push(`${relatif} : ${t.erreur}`);
      continue;
    }
    if (t.typeCouleur !== 2) {
      fautes.push(
        `${relatif} porte un canal alpha.\n` +
          `    Google exige « JPEG or 24-bit PNG (no alpha) » pour une capture.\n` +
          `    L'émulateur rend du RGBA : passe-les par « node scripts/play-captures.mjs ».`,
      );
    }
    const petit = Math.min(t.largeur, t.hauteur);
    const grand = Math.max(t.largeur, t.hauteur);
    if (petit < 320 || grand > 3840) {
      fautes.push(
        `${relatif} mesure ${t.largeur} × ${t.hauteur}.\n` +
          `    Google veut chaque côté entre 320 et 3840 px.`,
      );
    }
    if (grand > petit * 2.3) {
      fautes.push(
        `${relatif} mesure ${t.largeur} × ${t.hauteur}, soit un rapport de ` +
          `${(grand / petit).toFixed(2)}.\n` +
          `    Google refuse au-delà de 2,3 — « the maximum dimension can't be more\n` +
          `    than 2.3 times as long as the minimum dimension ».`,
      );
    }
    const poids = statSync(relatif).size;
    if (poids > 8 * 1024 * 1024) {
      fautes.push(`${relatif} pèse ${ko(poids)} : Google plafonne une capture à 8 Mo.`);
    }
  }
}

/* ------------------------------------------------------------------- verdict */

if (fautes.length) {
  console.error('\nLes visuels de la fiche Google Play ne tiennent pas :\n');
  for (const f of fautes) console.error(`  · ${f}\n`);
  console.error(
    'Référence : docs/android/depot-play.md § 5, et la page d’aide 9866151 de Google.\n',
  );
  process.exit(1);
}

console.log('Visuels de la fiche Play : dimensions, canal alpha et poids conformes.');
