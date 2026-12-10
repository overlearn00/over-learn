#!/usr/bin/env node
/**
 * BARRIÈRE « LE VERROU DE MARQUE NE PORTE PAS L'ACCENT » — côté web.
 *
 * POURQUOI ELLE EXISTE. Le 2026-12-10, Ibrahima a choisi « la bulle qui
 * parle » : une bulle de parole CORAIL. Le projet, lui, réserve le corail au
 * bouton qui fait avancer, et à lui seul. Poser la bulle en couleur dans
 * l'en-tête d'un écran qui porte déjà un bouton corail fait deux accents — et
 * le second est celui qui compte, celui qu'un enfant doit trouver sans
 * réfléchir.
 *
 * Le lot O3 a tranché : DANS L'INTERFACE, LE SYMBOLE EST MONOCHROME, de l'encre
 * du mot à côté de lui. La bulle en couleur continue de vivre là où rien ne lui
 * dispute l'œil — favicon, icônes d'application, documents. Le raisonnement
 * complet est dans
 * `docs/adr/0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md`.
 *
 * UNE DÉCISION DE CHARTE QUI NE VIT QUE DANS UN COMMENTAIRE SERA DÉFAITE PAR LE
 * LOT SUIVANT. C'est pour cela que cette barrière existe plutôt qu'une phrase
 * dans `logo.tsx` : elle fait ÉCHOUER la CI, et elle nomme le coupable.
 *
 * ELLE PEUT ÉCHOUER, ET C'EST TOUT SON INTÉRÊT (ADR 0078 : une commande qui
 * attend ne mesure pas). Pour la voir rouge, trois façons :
 *
 *     # 1. mettre le symbole en corail
 *     #    dans apps/web/app/globals.css, .ol-logo { color: var(--color-brand-accent) }
 *     node scripts/check-logo-accent.mjs   # -> code 1, « l'encre du symbole vaut le corail »
 *
 *     # 2. recopier le dessin à la main dans apps/web
 *     node scripts/check-logo-accent.mjs   # -> code 1, « seconde vérité »
 *
 *     # 3. retirer `symbol={false}` du pied de page, ou le poser ailleurs
 *     node scripts/check-logo-accent.mjs   # -> code 1, déclaration manquante
 *
 * CE QU'ELLE NE VOIT PAS, et c'est écrit plutôt que caché : elle lit du texte,
 * pas un rendu. Un écran qui poserait DEUX boutons corail par ailleurs lui
 * échappe (c'est `check-android-accent.mjs` qui tient ce contrôle côté Android,
 * et personne ne le tient encore côté web). Elle ne juge pas non plus
 * l'apostrophe corail du logotype : voir le point 1 ci-dessous.
 *
 * Usage : node scripts/check-logo-accent.mjs
 */
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import {
  componentRefs,
  semanticColors,
  semanticVarName,
} from '../packages/design-tokens/scripts/lib.mjs';
import { fichiersDuLogo } from '../packages/brand/scripts/build.mjs';

const RACINE = process.cwd();
const CSS = 'apps/web/app/globals.css';
const INTERFACE = ['apps/web/app', 'apps/web/components', 'apps/web/lib'];

const fautes = [];

/* --------------------------------------------------------------------------
   LE RELEVÉ — ce que la décision suppose vrai, écrit noir sur blanc
   -------------------------------------------------------------------------- */

/**
 * LES MONTAGES DU VERROU, et le nombre de routes que chacun sert.
 *
 * Ce relevé est le CŒUR de l'argument du lot O3, et c'est pour cela qu'il est
 * contrôlé et non simplement raconté.
 *
 * L'issue « le symbole en couleur là où il n'y a pas de geste à faire » a été
 * écartée parce que les trois montages du verrou sont des COQUILLES PARTAGÉES :
 * une coquille ne sait pas quelle route elle rend. Rendre la bulle corail sur
 * `/mentions/cgu` et monochrome sur `/` ferait changer de couleur la marque
 * d'une page à l'autre, à l'intérieur du MÊME en-tête — et obligerait chaque
 * route à porter une règle de charte, ce que ce projet refuse justement (la
 * logique ne vit pas dans Next.js).
 *
 * Le jour où un de ces montages ne sert plus qu'une route, cette raison tombe :
 * la question « en couleur ici ? » redevient décidable écran par écran, et elle
 * doit être REPRISE, pas héritée. La barrière le dira ce jour-là.
 */
const MONTAGES = [
  {
    fichier: 'apps/web/components/site-shell.tsx',
    quoi: 'coquille du site public (en-tête et pied de page)',
    routesMinimum: 2,
  },
  {
    fichier: 'apps/web/components/top-bar.tsx',
    quoi: "barre du haut de l'application",
    routesMinimum: 2,
  },
  {
    fichier: 'apps/web/components/auth-panel.tsx',
    quoi: "panneau de marque des écrans d'authentification",
    routesMinimum: 2,
  },
];

/**
 * LES MONTAGES QUI NE PORTENT PAS LE SYMBOLE, et pourquoi.
 *
 * Même motif que le `SANS_ACCENT` du lot A10 : une absence qui n'est pas
 * déclarée se lit comme un oubli, et le lot suivant la comble.
 */
const SANS_SYMBOLE = [
  {
    fichier: 'apps/web/components/site-shell.tsx',
    pourquoi:
      'Le pied de page du site public. Le verrou complet est en HAUT de la même' +
      ' page ; le remontrer en bas ne renforce rien — une bulle répétée sur un' +
      " écran n'est pas une identité deux fois plus forte, c'est la même chose dite" +
      ' deux fois. Le pied de page garde donc le logotype seul, sur son indigo.',
  },
  {
    fichier: 'apps/web/components/auth-panel.tsx',
    pourquoi:
      "Le panneau de marque des écrans d'authentification. À 1 280 px, l'écran de" +
      ' connexion porte DEUX verrous : celui de la barre du haut et celui de ce' +
      " panneau — relevé sur une capture, docs/screens/logo-o3/. C'est le PANNEAU qui" +
      ' cède, et non la barre, parce que sous 1 024 px ce panneau disparaît' +
      ' (globals.css) tandis que la barre du haut est là à toutes les largeurs : le' +
      ' symbole appartient à la COQUILLE, pas au contenu. Le panneau garde le mot en' +
      ' grand, qui est ce qui porte la promesse.',
  },
];

/**
 * LA RÈGLE QUE CES DEUX DÉCLARATIONS ÉCRIVENT, en une phrase : LE SYMBOLE VIT
 * DANS LA COQUILLE, PAS DANS LE CONTENU. L'en-tête du site public et la barre
 * du haut de l'application le portent ; ce qui se pose À L'INTÉRIEUR d'un écran
 * qu'une de ces coquilles habille déjà ne le reprend pas. Une bulle par écran,
 * toujours au même endroit — en haut, au début.
 */

/**
 * LES ÉCRANS OÙ LA BULLE POURRAIT ÊTRE CORAIL — aucun aujourd'hui, et c'est
 * une décision.
 *
 * La porte reste ouverte, mais elle se franchit en l'écrivant ici : un écran
 * qui est sa PROPRE coquille (donc pas un des montages partagés ci-dessus), qui
 * ne porte AUCUN bouton corail, et pour lequel on veut la bulle en couleur. Le
 * jour où un tel écran existe — un écran de bienvenue, une page de marque — il
 * se déclare ici avec sa raison, et personne n'a besoin de rouvrir l'ADR 0085
 * pour comprendre pourquoi il est différent.
 *
 * Tant que cette liste est vide, AUCUN appel de `<Logo>` ne doit demander la
 * couleur. C'est ce que contrôle le point 4.
 */
const BULLE_CORAIL_ADMISE = [];

/* --------------------------------------------------------------------------
   OUTILS
   -------------------------------------------------------------------------- */

function fichiersSous(dossier, extensions) {
  let entrees;
  try {
    entrees = readdirSync(dossier);
  } catch {
    return [];
  }
  return entrees.flatMap((entree) => {
    if (entree === 'node_modules' || entree.startsWith('.')) return [];
    const chemin = join(dossier, entree);
    if (statSync(chemin).isDirectory()) return fichiersSous(chemin, extensions);
    return extensions.some((e) => chemin.endsWith(e)) ? [chemin] : [];
  });
}

const sourcesInterface = INTERFACE.flatMap((d) => fichiersSous(join(RACINE, d), ['.ts', '.tsx']));
const css = readFileSync(join(RACINE, CSS), 'utf8');

/**
 * LA TABLE « nom de variable CSS -> valeur littérale », par mode.
 *
 * Elle est construite depuis `tokens.json` par la MÊME bibliothèque que
 * `pnpm tokens:check`. Rien n'est recopié : changer le corail dans les tokens
 * change ce que cette barrière compare.
 */
function tableDesVariables(mode) {
  const table = new Map();
  for (const [cle, valeur] of Object.entries(semanticColors(mode))) {
    table.set(semanticVarName('color', cle), valeur);
  }
  // Les tokens de composant gardent une référence `var(--color-…)` : on la suit
  // d'un cran, ce qui suffit (la couche composant ne s'empile pas sur elle-même).
  for (const [cle, brut] of Object.entries(componentRefs())) {
    const vise = /^var\((--[a-z0-9-]+)\)$/.exec(brut);
    if (!vise) continue;
    const valeur = table.get(vise[1]);
    if (valeur) table.set(`--ol-${cle.replaceAll('.', '-')}`, valeur);
  }
  return table;
}

const PAR_MODE = { light: tableDesVariables('light'), dark: tableDesVariables('dark') };

/**
 * LE DÉBUT DU CONTOUR DE LA MARQUE, pris là où il est généré — pas recopié ici.
 *
 * Cette barrière refuse qu'on écrive le dessin en clair dans `apps/web`. Elle ne
 * peut donc pas l'écrire elle-même : elle le demande à `build.mjs`, la même
 * source que `check-logo-tokens.mjs`. Soixante caractères suffisent à
 * reconnaître un copier-coller sans dépendre de la fin du tracé, qui change dès
 * qu'une lettre bouge.
 */
const MARQUE_TRACE_DEBUT = (() => {
  const entree = fichiersDuLogo().find(([chemin]) => chemin.endsWith('web/marque.ts'));
  if (!entree) {
    fautes.push(
      'packages/brand/scripts/build.mjs ne produit plus « generated/web/marque.ts » : le web ' +
        "n'a plus de source de dessin, et cette barrière ne peut plus repérer un copier-coller.",
    );
    return null;
  }
  const trace = /MARQUE_TRACE =\s*'([^']+)'/.exec(entree[1]);
  return trace ? trace[1].slice(0, 60) : null;
})();

/** La valeur du corail, résolue — jamais écrite. */
const CORAIL = {
  light: PAR_MODE.light.get('--ol-logo-bubble'),
  dark: PAR_MODE.dark.get('--ol-logo-bubble'),
};
for (const [mode, valeur] of Object.entries(CORAIL)) {
  if (!valeur) {
    fautes.push(
      `Le token « logo.bubble » ne se résout plus en mode ${mode} : cette barrière ne peut ` +
        'plus comparer quoi que ce soit. Vérifier packages/design-tokens/tokens.json.',
    );
  }
}

/* --------------------------------------------------------------------------
   1. L'ENCRE DU SYMBOLE N'EST JAMAIS LE CORAIL
   -------------------------------------------------------------------------- */

/**
 * Les règles CSS qui donnent une encre au verrou. Le symbole prend
 * `currentColor`, donc la `color` de la règle qui le contient : contrôler ces
 * `color` contrôle le symbole.
 *
 * `.ol-logo__mark` — l'apostrophe — est VOLONTAIREMENT hors de cette liste, et
 * ce n'est pas un trou. L'apostrophe corail est le logotype de la charte v2
 * d'Aïda ; elle existait avant ce lot et personne ne l'a jamais comptée comme
 * un accent. Et elle ne l'est pas : à la taille du verrou, l'apostrophe couvre
 * une vingtaine de pixels carrés, la bulle plus de quatre cents — vingt fois
 * plus. Un glyphe coloré signe ; un aplat de la taille d'un bouton concurrence.
 */
const SELECTEURS_DU_VERROU = ['.ol-logo', '.ol-logo--on-inverse', '.ol-logo--on-accent'];

for (const selecteur of SELECTEURS_DU_VERROU) {
  // Le bloc de la règle : du sélecteur exact jusqu'à l'accolade fermante.
  const motif = new RegExp(
    `(^|[\\s,])${selecteur.replace('.', '\\.')}\\s*(,[^{]*)?\\{([^}]*)\\}`,
    'm',
  );
  const trouve = motif.exec(css);
  if (!trouve) {
    fautes.push(
      `${CSS} : la règle « ${selecteur} » a disparu. Le symbole du verrou prend son encre ` +
        'de cette règle ; sans elle, cette barrière ne contrôle plus rien.',
    );
    continue;
  }
  const couleur = /(?:^|[\s;])color:\s*var\((--[a-z0-9-]+)\)/.exec(trouve[3]);
  if (!couleur) {
    fautes.push(
      `${CSS} : « ${selecteur} » ne pose plus de « color: var(--…) ». Soit l'encre du verrou ` +
        "est devenue une valeur en dur, soit elle est héritée d'ailleurs : dans les deux cas " +
        'cette barrière ne peut plus dire si le symbole est corail.',
    );
    continue;
  }
  for (const mode of ['light', 'dark']) {
    const valeur = PAR_MODE[mode].get(couleur[1]);
    if (!valeur) {
      fautes.push(
        `${CSS} : « ${selecteur} » emploie ${couleur[1]}, qui ne correspond à aucun token ` +
          `de couleur en mode ${mode}. Une encre de marque ne s'invente pas.`,
      );
      continue;
    }
    if (valeur.toUpperCase() === String(CORAIL[mode]).toUpperCase()) {
      fautes.push(
        `${CSS} : « ${selecteur} » donne au symbole l'encre ${couleur[1]} = ${valeur}, ` +
          `c'est-à-dire LE CORAIL (logo.bubble, mode ${mode}). Le corail de l'interface est ` +
          "celui du bouton qui fait avancer, et de lui seul : un symbole corail dans l'en-tête " +
          "d'un écran qui porte un tel bouton fait deux accents, et aucun des deux ne dit plus " +
          "« c'est par là ». Voir docs/adr/0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md.",
      );
    }
  }
}

/* --------------------------------------------------------------------------
   2. AUCUN FICHIER DE MARQUE EN COULEUR N'EST TIRÉ DANS L'INTERFACE
   -------------------------------------------------------------------------- */

/**
 * Les fichiers de marque qui portent le corail en dur. Ils sont légitimes dans
 * `apps/web/public/` (la favicon est un fichier servi, pas un écran) et
 * interdits dans le code des écrans — les y importer contournerait le point 1
 * sans toucher au CSS.
 */
const MARQUE_EN_COULEUR = ['logo.svg', 'logo-sombre.svg', 'icone.svg', 'icone-sombre.svg'];

for (const chemin of sourcesInterface) {
  const contenu = readFileSync(chemin, 'utf8');
  const relatif = relative(RACINE, chemin);
  for (const fichier of MARQUE_EN_COULEUR) {
    if (new RegExp(`@over-learn/brand/${fichier.replace('.', '\\.')}`).test(contenu)) {
      fautes.push(
        `${relatif} : importe « @over-learn/brand/${fichier} », qui porte le corail en dur. ` +
          "Dans l'interface, le symbole est monochrome et prend l'encre du texte : " +
          '« @over-learn/brand/web/marque » plus un remplissage « currentColor ». ' +
          'Les fichiers en couleur servent la favicon et les icônes, pas les écrans.',
      );
    }
  }
}

/* --------------------------------------------------------------------------
   3. LE DESSIN N'EST PAS RECOPIÉ — une seule vérité
   -------------------------------------------------------------------------- */

for (const chemin of sourcesInterface) {
  const contenu = readFileSync(chemin, 'utf8');
  const relatif = relative(RACINE, chemin);
  if (MARQUE_TRACE_DEBUT && contenu.includes(MARQUE_TRACE_DEBUT)) {
    fautes.push(
      `${relatif} : contient le début du contour de la marque écrit en clair. Le dessin est ` +
        'GÉNÉRÉ par packages/brand/scripts/build.mjs depuis packages/brand/geometrie.mjs, et ' +
        'la barrière scripts/check-logo-tokens.mjs le recalcule. Recopié ici, il deviendrait ' +
        "une seconde vérité : le jour où la géométrie bouge, le site garderait l'ancien " +
        'dessin en silence. Importer « @over-learn/brand/web/marque ».',
    );
  }
}

/* --------------------------------------------------------------------------
   4. CHAQUE ABSENCE DE SYMBOLE EST DÉCLARÉE, ET AUCUNE COULEUR N'EST DEMANDÉE
   -------------------------------------------------------------------------- */

const declaresSansSymbole = new Set(SANS_SYMBOLE.map((e) => e.fichier));
const trouvesSansSymbole = new Set();

for (const chemin of sourcesInterface) {
  const contenu = readFileSync(chemin, 'utf8');
  const relatif = relative(RACINE, chemin);

  // Le MONTAGE, et non le commentaire : on ne cherche la propriété qu'À
  // L'INTÉRIEUR d'une balise <Logo …>. Sans cela, la barrière accusait
  // `logo.tsx` lui-même, dont la documentation cite « symbol={false} » pour
  // expliquer à quoi la propriété sert.
  if (/<Logo[^>]*symbol=\{false\}/.test(contenu)) trouvesSansSymbole.add(relatif);

  // Une propriété qui réclamerait la bulle en couleur. Elle n'existe pas dans
  // le composant : si elle apparaît, c'est que le lot suivant l'a ajoutée, et
  // la liste BULLE_CORAIL_ADMISE doit le dire avant.
  if (
    /<Logo[^>]*(?:symbolColor|symbolCorail|coloredSymbol|symbol="(?:color|corail)")/.test(contenu)
  ) {
    if (!BULLE_CORAIL_ADMISE.some((e) => e.fichier === relatif)) {
      fautes.push(
        `${relatif} : demande le symbole EN COULEUR, et aucun écran n'est déclaré pour cela. ` +
          'La bulle corail dans un écran se décide — un écran qui est sa propre coquille, sans ' +
          'bouton corail — et se déclare dans la liste BULLE_CORAIL_ADMISE de ce fichier, avec ' +
          'sa raison. Voir docs/adr/0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md.',
      );
    }
  }
}

for (const relatif of trouvesSansSymbole) {
  if (!declaresSansSymbole.has(relatif)) {
    fautes.push(
      `${relatif} : pose « symbol={false} » sans que ce fichier soit déclaré dans la liste ` +
        'SANS_SYMBOLE de ce fichier. Un verrou sans son symbole est une décision — le pied de ' +
        "page du site public n'en montre pas parce que l'en-tête de la même page le montre " +
        'déjà. Non déclarée, cette absence se lit comme un oubli, et le lot suivant la comble.',
    );
  }
}

for (const entree of SANS_SYMBOLE) {
  if (!trouvesSansSymbole.has(entree.fichier)) {
    fautes.push(
      `${entree.fichier} : déclaré SANS_SYMBOLE, mais ne pose plus « symbol={false} ». Soit le ` +
        'symbole y a été remis — et la déclaration doit partir —, soit le fichier a changé de ' +
        'nom. Une déclaration qui ne correspond plus à rien finit par couvrir autre chose.',
    );
  }
}

/* --------------------------------------------------------------------------
   5. LES COQUILLES QUI PORTENT LE VERROU SONT BIEN PARTAGÉES
   -------------------------------------------------------------------------- */

const routes = fichiersSous(join(RACINE, 'apps/web/app'), ['.tsx']).filter((c) =>
  /\/(page|layout)\.tsx$/.test(c),
);

for (const montage of MONTAGES) {
  const contenu = (() => {
    try {
      return readFileSync(join(RACINE, montage.fichier), 'utf8');
    } catch {
      return null;
    }
  })();

  if (contenu === null) {
    fautes.push(
      `${montage.fichier} : déclaré comme montage du verrou (${montage.quoi}), mais absent. ` +
        'Le relevé qui justifie le choix du monochrome ne décrit plus le dépôt.',
    );
    continue;
  }

  if (!/<Logo\b/.test(contenu)) {
    fautes.push(
      `${montage.fichier} : déclaré comme montage du verrou (${montage.quoi}), mais ne rend ` +
        'plus <Logo>. Si le verrou a déménagé, le relevé de ce fichier doit suivre — sinon la ' +
        'barrière contrôle un endroit où il ne se passe plus rien.',
    );
    continue;
  }

  const composant = montage.fichier.replace(/^.*\/([^/]+)\.tsx$/, '$1');
  const utilisateurs = [...sourcesInterface, ...routes].filter((c) => {
    if (c === join(RACINE, montage.fichier)) return false;
    return new RegExp(`@/components/${composant}'`).test(readFileSync(c, 'utf8'));
  });

  // Les routes se comptent en remontant d'un cran : une coquille peut être
  // rendue par une autre coquille (`shell.tsx` rend `top-bar.tsx`), et ce sont
  // les ROUTES servies qui comptent, pas les intermédiaires.
  const atteintes = new Set();
  for (const utilisateur of utilisateurs) {
    if (/\/(page|layout)\.tsx$/.test(utilisateur)) {
      atteintes.add(relative(RACINE, utilisateur));
      continue;
    }
    const intermediaire = utilisateur.replace(/^.*\/([^/]+)\.tsx$/, '$1');
    for (const route of routes) {
      if (new RegExp(`@/components/${intermediaire}'`).test(readFileSync(route, 'utf8'))) {
        atteintes.add(relative(RACINE, route));
      }
    }
  }

  if (atteintes.size < montage.routesMinimum) {
    fautes.push(
      `${montage.fichier} (${montage.quoi}) ne sert plus que ${atteintes.size} route(s). ` +
        "C'est la raison même pour laquelle le symbole est monochrome qui tombe : une coquille " +
        'PARTAGÉE ne sait pas quelle route elle rend, donc elle ne peut pas être corail ici et ' +
        "monochrome là. Devenue une coquille d'un seul écran, la question « en couleur ? » " +
        'redevient décidable, et elle doit être REPRISE — pas héritée. Trancher, puis mettre à ' +
        'jour ce relevé (et BULLE_CORAIL_ADMISE si la réponse est oui).',
    );
  }
}

/* --------------------------------------------------------------------------
   VERDICT
   -------------------------------------------------------------------------- */

if (fautes.length) {
  console.error('[logo-accent] le verrou de marque ne respecte plus la règle d’un seul accent :');
  for (const faute of fautes) console.error(`  - ${faute}`);
  process.exit(1);
}

console.log(
  `[logo-accent] ${MONTAGES.length} montages du verrou, encre jamais corail ` +
    `(corail = ${CORAIL.light} / ${CORAIL.dark}), ${SANS_SYMBOLE.length} absence(s) déclarée(s), ` +
    `${BULLE_CORAIL_ADMISE.length} écran(s) où la bulle peut être corail.`,
);
