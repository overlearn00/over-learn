#!/usr/bin/env node
/**
 * BARRIÈRE « lecture-parité » — l'écran de lecture propose la MÊME chose sur
 * les trois sources : la fonction SQL, le web, iOS.
 *
 * POURQUOI ELLE EXISTE (défauts D1 et D5 de `docs/ios/audit-i4.md`).
 *
 * Les bornes du confort de lecture — taille, interligne, espacement des
 * lettres, vitesse de la voix — sont décidées par `set_reading_preferences`,
 * qui ramène toute valeur hors bornes, pour les trois clients à la fois
 * (ADR 0059). LA SOURCE EST DONC LA FONCTION SQL, et c'est le seul endroit où
 * ces nombres décident de quelque chose.
 *
 * Mais chaque client doit aussi DESSINER des boutons et des curseurs qui ne
 * proposent pas l'impossible, et il doit le faire avant la première écriture :
 * un écran qui demanderait les bornes à la base ne saurait rien dessiner hors
 * ligne. Les trois copies existent donc par nécessité — et une valeur dupliquée
 * est une valeur qui divergera. C'est la même maladie que la géométrie d'avatar
 * écrite trois fois, et c'est le même remède : une barrière, pas un commentaire
 * demandant de ne pas le faire.
 *
 * Ce que l'audit d'I4 a trouvé, et que ceci ferme : l'épreuve Swift qui se
 * réclamait de la fonction SQL — « LES CRANS SONT CEUX DE LA FONCTION SQL » —
 * comparait `ReadingComfort` à `ReadingComfort`. Elle aurait échoué si le code
 * Swift cessait de borner, JAMAIS si la fonction SQL changeait de bornes. Le
 * jour où Aïda fait élargir une borne en base, l'enfant du web irait jusqu'à la
 * nouvelle valeur et celui d'iOS resterait à l'ancienne, « A+ » désactivé sans
 * explication — et personne ne le verrait avant une capture.
 *
 * ELLE TIENT AUSSI LA CLÉ DU BOUTON DE FIN DE LECTURE (défaut D1), parce que
 * c'est le même écran et le même genre de dérive : le web et iOS employaient
 * deux clés différentes pour le même bouton, et rien ne le disait. Côté iOS,
 * c'était `courses.title` — le TITRE de l'onglet — sur le grand bouton corail
 * de la dernière page : un bouton doit dire ce qu'il FAIT.
 *
 * CE QU'ELLE NE PEUT PAS VOIR, écrit plutôt que caché :
 *
 *   - la base RÉELLE. Elle lit le FICHIER de migration, comme la barrière de
 *     l'avatar lit le code des trois clients : une barrière de CI sans base ne
 *     peut pas interroger Postgres. Ce que la Recette exécute est ce que ces
 *     migrations ont écrit, et seul le workflow de déploiement y écrit
 *     (ADR 0064) — la lecture du fichier est donc fidèle tant que personne
 *     n'écrit à la main dans la base, ce que le projet interdit déjà ;
 *   - le RENDU. Elle compare des nombres déclarés, pas des pixels. Deux clients
 *     peuvent porter les mêmes crans et les dessiner différemment ; cela se
 *     juge sur des captures, et nulle part ailleurs.
 *
 * ANDROID EST ENTRÉ ICI AU LOT A10. L'en-tête disait, au lot I4 : « Android.
 * L'écran de lecture n'existe pas encore côté Compose. Le jour où il arrive, il
 * s'ajoute ici. » Il est arrivé au lot A4, et il est resté hors de cette
 * barrière six lots de plus — c'est-à-dire qu'un troisième jeu de crans vivait
 * dans le dépôt sans que rien ne le compare aux deux autres.
 *
 * Ce qui est comparé côté Android, et c'est volontairement AUTRE CHOSE que pour
 * iOS : les quatre crans de taille, les trois pas et les cinq défauts, oui —
 * mais PAS les bornes, parce qu'Android n'en a aucune, par décision. Là où iOS
 * désactive le bouton au bout de course, Android laisse partir la valeur et
 * affiche CELLE QUE LA BASE RETIENT (ADR 0059). La barrière vérifie donc
 * l'inverse : qu'aucun bornage ne s'est glissé dans le confort en Kotlin. Un
 * `coerceIn` ajouté là par bonne volonté serait la quatrième écriture de la
 * même règle, et la première à mentir en silence le jour où Aïda élargit une
 * borne en base.
 *
 * Usage : node scripts/check-lecture-parite.mjs
 */
import { readFileSync, readdirSync } from 'node:fs';

const MIGRATIONS = 'supabase/migrations';
const SWIFT_MODELES = 'apps/ios/OverlearnKit/Sources/OverlearnKit/Child/ReadingModels.swift';
const SWIFT_ECRAN = 'apps/ios/Overlearn/Child/ReadingView.swift';
const WEB_LIB = 'apps/web/lib/reading.ts';
const WEB_REGLAGES = 'apps/web/components/reading-settings.tsx';
const WEB_ECRAN = 'apps/web/app/enfant/lire/[type]/[slug]/page.tsx';
const KOTLIN_MODELES =
  'apps/android/core/src/main/kotlin/fr/overlearn/core/enfant/LectureModels.kt';

const erreurs = [];

/** Lire un fichier, ou signaler son absence plutôt que de lever. */
function lire(chemin) {
  try {
    return readFileSync(chemin, 'utf8');
  } catch {
    erreurs.push(`${chemin} : fichier introuvable — barrière à relire.`);
    return '';
  }
}

/**
 * LA MIGRATION LA PLUS RÉCENTE QUI DÉFINIT `set_reading_preferences`.
 *
 * Les migrations sont horodatées et jamais modifiées après coup : la dernière
 * qui redéfinit la fonction est donc celle que la base exécute. Chercher par
 * nom de fichier serait fragile — on cherche par contenu, et on trie par nom,
 * qui EST l'ordre chronologique.
 */
function migrationDeLaFonction() {
  const fichiers = readdirSync(MIGRATIONS)
    .filter((nom) => nom.endsWith('.sql'))
    .sort();
  const porteuses = fichiers.filter((nom) => {
    const texte = readFileSync(`${MIGRATIONS}/${nom}`, 'utf8');
    return /create\s+(?:or\s+replace\s+)?function\s+public\.set_reading_preferences/i.test(texte);
  });
  if (porteuses.length === 0) {
    erreurs.push(
      `${MIGRATIONS} : aucune migration ne définit public.set_reading_preferences — ` +
        'barrière à relire (la fonction a été renommée ou supprimée).',
    );
    return null;
  }
  const nom = porteuses[porteuses.length - 1];
  return { nom, texte: readFileSync(`${MIGRATIONS}/${nom}`, 'utf8') };
}

/** `least(greatest(v_size, 1), 1.6)` → `[1, 1.6]`. */
function bornesSQL(texte, champ, ou) {
  const motif = new RegExp(
    `least\\s*\\(\\s*greatest\\s*\\(\\s*v_${champ}\\s*,\\s*([0-9.]+)\\s*\\)\\s*,\\s*([0-9.]+)\\s*\\)`,
  );
  const trouve = motif.exec(texte);
  if (!trouve) {
    erreurs.push(
      `${ou} : la borne de « ${champ} » ne s'écrit plus least(greatest(v_${champ}, min), max) — ` +
        'barrière à relire. Les clients ne peuvent plus être comparés à la source.',
    );
    return null;
  }
  return [Number(trouve[1]), Number(trouve[2])];
}

/** Un défaut du bloc `v_defaults` de la fonction : `'line', 1.8` → `1.8`. */
function defautSQL(texte, champ, ou) {
  const bloc = /v_defaults\s+constant\s+jsonb\s*:=\s*jsonb_build_object\(([\s\S]*?)\);/.exec(texte);
  if (!bloc) {
    erreurs.push(`${ou} : le bloc v_defaults n'existe plus — barrière à relire.`);
    return null;
  }
  const trouve = new RegExp(`'${champ}'\\s*,\\s*'?([A-Za-z0-9.]+)'?`).exec(bloc[1]);
  if (!trouve) {
    erreurs.push(`${ou} : le défaut de « ${champ} » est absent de v_defaults — barrière à relire.`);
    return null;
  }
  const brut = trouve[1];
  return /^[0-9.]+$/.test(brut) ? Number(brut) : brut;
}

/** `public static let size: ClosedRange<Double> = 1...1.6` → `[1, 1.6]`. */
function bornesSwift(texte, champ) {
  const motif = new RegExp(
    `static let ${champ}: ClosedRange<Double> = ([0-9.]+)\\s*\\.\\.\\.\\s*([0-9.]+)`,
  );
  const trouve = motif.exec(texte);
  if (!trouve) {
    erreurs.push(
      `${SWIFT_MODELES} : ReadingComfort.${champ} n'est plus un ClosedRange littéral — ` +
        'barrière à relire.',
    );
    return null;
  }
  return [Number(trouve[1]), Number(trouve[2])];
}

/** `static let lineStep = 0.2` → `0.2`. */
function nombreSwift(texte, nom, ou) {
  const trouve = new RegExp(`static let ${nom}(?::\\s*Double)? = ([0-9.]+)`).exec(texte);
  if (!trouve) {
    erreurs.push(`${ou} : la constante ${nom} est absente — barrière à relire.`);
    return null;
  }
  return Number(trouve[1]);
}

/** Les défauts de `ReadingPreferences.init`, qui sont ceux de la fonction SQL. */
function defautSwift(texte, champ) {
  // Depuis la déclaration de la structure : le fichier porte plusieurs
  // initialiseurs, et c'est celui de ReadingPreferences qui porte les défauts.
  const structure = /struct ReadingPreferences[\s\S]*?public init\(([\s\S]*?)\n    \) \{/.exec(
    texte,
  );
  const bloc = structure;
  if (!bloc) {
    erreurs.push(`${SWIFT_MODELES} : l'initialiseur de ReadingPreferences a changé de forme.`);
    return null;
  }
  const trouve = new RegExp(`${champ}:\\s*\\w+ = \\.?([A-Za-z0-9.]+)`).exec(bloc[1]);
  if (!trouve) {
    erreurs.push(`${SWIFT_MODELES} : le défaut de « ${champ} » est absent — barrière à relire.`);
    return null;
  }
  const brut = trouve[1];
  return /^[0-9.]+$/.test(brut) ? Number(brut) : brut;
}

/** Une liste de nombres déclarée en Swift ou en TypeScript. */
function liste(texte, motif, ou, quoi) {
  const bloc = motif.exec(texte);
  if (!bloc) {
    erreurs.push(`${ou} : ${quoi} est introuvable — barrière à relire.`);
    return null;
  }
  return [...bloc[1].matchAll(/[0-9.]+/g)].map((m) => Number(m[0]));
}

/** `min="1.4"` et `max="2.6"` du curseur `reading-<champ>`, côté web. */
function bornesWeb(texte, champ) {
  const bloc = new RegExp(`id="reading-${champ}"([\\s\\S]{0,400}?)/>`).exec(texte);
  if (!bloc) {
    erreurs.push(`${WEB_REGLAGES} : le curseur « reading-${champ} » est introuvable.`);
    return null;
  }
  const lire1 = (nom) => {
    const t = new RegExp(`${nom}="([0-9.]+)"`).exec(bloc[1]);
    if (!t) {
      erreurs.push(`${WEB_REGLAGES} : « reading-${champ} » n'a plus d'attribut ${nom}.`);
      return null;
    }
    return Number(t[1]);
  };
  return { min: lire1('min'), max: lire1('max'), step: lire1('step') };
}

/** Deux valeurs doivent être égales, et on dit laquelle s'écarte de la source. */
function memeValeur(quoi, source, copies) {
  for (const [ou, valeur] of copies) {
    if (valeur === null || valeur === undefined) continue;
    const a = JSON.stringify(source);
    const b = JSON.stringify(valeur);
    if (a !== b) {
      erreurs.push(
        `${quoi} : ${ou} dit ${b}, la fonction SQL dit ${a}. ` +
          'La source est la fonction SQL : si la valeur doit changer, elle change ' +
          "d'abord en base, par une migration, et les copies suivent.",
      );
    }
  }
}

// ---------------------------------------------------------------------------
// LES VALEURS CÔTÉ ANDROID (lot A10)
// ---------------------------------------------------------------------------

/** `public const val PAS_INTERLIGNE: Double = 0.2` → `0.2`. */
function nombreKotlin(texte, nom) {
  const trouve = new RegExp(`${nom}:\\s*Double\\s*=\\s*([0-9.]+)`).exec(texte);
  if (!trouve) {
    erreurs.push(`${KOTLIN_MODELES} : la constante ${nom} est absente — barrière à relire.`);
    return null;
  }
  return Number(trouve[1]);
}

/**
 * LES DÉFAUTS DE `ConfortDeLecture`, lus dans les valeurs par défaut de ses
 * paramètres — c'est là qu'ils vivent en Kotlin, et le fichier dit déjà qu'ils
 * sont « une COPIE des défauts de la fonction SQL ».
 *
 * `police` rend le CODE de la police (`lexend`) et non le nom de la constante
 * (`LEXEND`) : c'est le code que la base porte, et la correspondance est lue
 * dans l'énumération du même fichier plutôt que devinée par un `toLowerCase`.
 */
function defautKotlin(texte, champ) {
  const bloc = /data class ConfortDeLecture\(([\s\S]*?)\n\) \{/.exec(texte);
  if (!bloc) {
    erreurs.push(`${KOTLIN_MODELES} : ConfortDeLecture a changé de forme — barrière à relire.`);
    return null;
  }
  const trouve = new RegExp(`val ${champ}: \\w+ = ([A-Za-z0-9_.]+)`).exec(bloc[1]);
  if (!trouve) {
    erreurs.push(`${KOTLIN_MODELES} : le défaut de « ${champ} » est absent — barrière à relire.`);
    return null;
  }
  const brut = trouve[1];
  if (/^[0-9.]+$/.test(brut)) return Number(brut);
  const constante = brut.split('.').pop();
  const code = new RegExp(`${constante}\\("([a-z]+)"\\)`).exec(texte);
  if (!code) {
    erreurs.push(
      `${KOTLIN_MODELES} : la police par défaut est ${brut}, dont le code est introuvable.`,
    );
    return null;
  }
  return code[1];
}

/**
 * AUCUN BORNAGE DANS LE CONFORT EN KOTLIN, et c'est une décision (ADR 0059 et
 * l'en-tête de `LectureModels.kt`, « LES BORNES NE SONT PAS ICI »).
 *
 * Elle se perd facilement : borner une valeur avant de l'envoyer paraît
 * prudent. Ce que cela produit vraiment, c'est un écran qui affiche une valeur
 * que la base n'a pas retenue — et, le jour où une borne s'élargit en base,
 * un « A+ » qui ne fait plus rien sans que personne ne sache pourquoi.
 */
function bornageKotlin(texte) {
  const bloc = /data class ConfortDeLecture\(([\s\S]*?)\n\}\n/.exec(texte);
  if (!bloc) return;
  const fautifs = [...bloc[1].matchAll(/\b(coerceIn|coerceAtLeast|coerceAtMost|clamp)\b/g)];
  for (const faute of fautifs) {
    erreurs.push(
      `${KOTLIN_MODELES} : \`${faute[1]}\` dans ConfortDeLecture. Le confort N'EST PAS borné ` +
        "côté client : `set_reading_preferences` ramène la valeur et rend celle qu'elle " +
        "retient (ADR 0059). Borner ici afficherait un réglage que la base n'a pas gardé.",
    );
  }
}

// ---------------------------------------------------------------------------
// 1. LES BORNES DU CONFORT : la fonction SQL décide, le web et iOS recopient.
// ---------------------------------------------------------------------------

const migration = migrationDeLaFonction();
const swiftModeles = lire(SWIFT_MODELES);
const webLib = lire(WEB_LIB);
const webReglages = lire(WEB_REGLAGES);
const kotlinModeles = lire(KOTLIN_MODELES);

bornageKotlin(kotlinModeles);

if (migration) {
  const ou = `${MIGRATIONS}/${migration.nom}`;

  for (const champ of ['size', 'line', 'letter', 'rate']) {
    const sql = bornesSQL(migration.texte, champ, ou);
    if (!sql) continue;
    const copies = [
      [`${SWIFT_MODELES} (ReadingComfort.${champ})`, bornesSwift(swiftModeles, champ)],
    ];
    // La taille n'est pas un curseur côté web mais une liste de crans : elle
    // est comparée plus bas, par ses quatre valeurs.
    if (champ !== 'size') {
      const web = bornesWeb(webReglages, champ);
      if (web && web.min !== null && web.max !== null) {
        copies.push([`${WEB_REGLAGES} (reading-${champ})`, [web.min, web.max]]);
      }
    }
    memeValeur(`borne « ${champ} »`, sql, copies);
  }

  // Les quatre crans de taille : ils doivent tenir DANS la borne SQL, et être
  // les mêmes des deux côtés. Le premier et le dernier sont les bouts.
  const sqlTaille = bornesSQL(migration.texte, 'size', ou);
  const cransSwift = liste(
    swiftModeles,
    /static let sizes: \[Double\] = \[([^\]]*)\]/,
    SWIFT_MODELES,
    'ReadingPreferences.sizes',
  );
  const cransWeb = liste(webLib, /READING_SIZES = \[([^\]]*)\]/, WEB_LIB, 'READING_SIZES');
  const cransHTML = [...webReglages.matchAll(/<option value="([0-9.]+)">\{labels\.sizes\./g)].map(
    (m) => Number(m[1]),
  );
  const cransKotlin = liste(
    kotlinModeles,
    /val TAILLES: List<Double> = listOf\(([^)]*)\)/,
    KOTLIN_MODELES,
    'ConfortDeLecture.TAILLES',
  );
  if (cransSwift && cransWeb) {
    memeValeur('les quatre crans de taille', cransWeb, [
      [`${SWIFT_MODELES} (ReadingPreferences.sizes)`, cransSwift],
      ...(cransHTML.length > 0 ? [[`${WEB_REGLAGES} (<option>)`, cransHTML]] : []),
      ...(cransKotlin ? [[`${KOTLIN_MODELES} (ConfortDeLecture.TAILLES)`, cransKotlin]] : []),
    ]);
  }
  if (sqlTaille && cransSwift && cransSwift.length > 0) {
    const premier = cransSwift[0];
    const dernier = cransSwift[cransSwift.length - 1];
    if (premier !== sqlTaille[0] || dernier !== sqlTaille[1]) {
      erreurs.push(
        `les crans de taille vont de ${premier} à ${dernier}, la fonction SQL borne ` +
          `de ${sqlTaille[0]} à ${sqlTaille[1]}. Un cran hors borne serait ramené par la ` +
          "base sans que l'écran le dise ; une borne non atteinte laisse « A+ » " +
          'désactivé avant le maximum.',
      );
    }
  }

  // Les défauts : ce que l'écran affiche AVANT la première écriture. Un défaut
  // qui diverge donne deux conforts différents pour le même enfant selon
  // l'appareil par lequel il commence.
  for (const champ of ['size', 'line', 'letter', 'rate', 'font']) {
    const sql = defautSQL(migration.texte, champ, ou);
    if (sql === null) continue;
    const champKotlin = {
      size: 'taille',
      line: 'interligne',
      letter: 'lettres',
      rate: 'vitesse',
      font: 'police',
    }[champ];
    memeValeur(`défaut « ${champ} »`, sql, [
      [`${SWIFT_MODELES} (ReadingPreferences.init)`, defautSwift(swiftModeles, champ)],
      [
        `${KOTLIN_MODELES} (ConfortDeLecture.${champKotlin})`,
        defautKotlin(kotlinModeles, champKotlin),
      ],
    ]);
  }

  // Le PAS d'un geste n'est pas dans la fonction SQL — elle ne connaît que les
  // bornes. Il doit quand même être le même des deux côtés, sinon le même
  // nombre d'appuis ne donne pas le même réglage.
  for (const [champ, nom, nomKotlin] of [
    ['line', 'lineStep', 'PAS_INTERLIGNE'],
    ['letter', 'letterStep', 'PAS_LETTRES'],
    ['rate', 'rateStep', 'PAS_VITESSE'],
  ]) {
    const web = bornesWeb(webReglages, champ);
    const swift = nombreSwift(swiftModeles, nom, SWIFT_MODELES);
    const kotlin = nombreKotlin(kotlinModeles, nomKotlin);
    if (web && web.step !== null && swift !== null && web.step !== swift) {
      erreurs.push(
        `pas de « ${champ} » : ${SWIFT_MODELES} dit ${swift}, ${WEB_REGLAGES} dit ${web.step}. ` +
          'Le même nombre de gestes doit donner le même confort sur les deux clients.',
      );
    }
    if (web && web.step !== null && kotlin !== null && web.step !== kotlin) {
      erreurs.push(
        `pas de « ${champ} » : ${KOTLIN_MODELES} dit ${kotlin}, ${WEB_REGLAGES} dit ${web.step}. ` +
          'Le même nombre de gestes doit donner le même confort sur les trois clients — ' +
          "sinon six appuis sur « A+ » ne donnent pas la même lecture d'un appareil à " +
          "l'autre, et l'enfant le ressent sans pouvoir le nommer.",
      );
    }
  }
}

// ---------------------------------------------------------------------------
// 2. LA CLÉ DU BOUTON DE FIN DE LECTURE : la même sur les deux clients.
// ---------------------------------------------------------------------------

const swiftEcran = lire(SWIFT_ECRAN);
const webEcran = lire(WEB_ECRAN);

/**
 * LA CLÉ DU GRAND BOUTON DE LA DERNIÈRE PAGE, repérée par son identifiant
 * d'accessibilité — `bouton-fin-lecture`. Celui-là est stable : il sert aux
 * captures et aux épreuves d'interface, et il distingue ce bouton de l'autre
 * sortie de l'écran, celle de l'en-tête (`bouton-retour-cours`), qui porte
 * déjà la même clé que la barre d'outils du web.
 *
 * On lit la clé AVANT l'identifiant parce que SwiftUI écrit l'étiquette dans
 * le `label:` et l'identifiant après le style : le bloc va donc du `Button`
 * jusqu'à son `accessibilityIdentifier`.
 */
const cleSwift = (() => {
  const bloc =
    /Text\(translator\("([^"]+)"\)\)[\s\S]{0,400}?accessibilityIdentifier\("bouton-fin-lecture"\)/.exec(
      swiftEcran,
    );
  if (!bloc) {
    erreurs.push(
      `${SWIFT_ECRAN} : le bouton « bouton-fin-lecture » n'affiche plus ` +
        "directement une clé, ou a changé d'identifiant — barrière à relire.",
    );
    return null;
  }
  return bloc[1];
})();

/** La clé que le web passe en `back:` au même écran. */
const cleWeb = (() => {
  const bloc = /back: t\('([^']+)'\)/.exec(webEcran);
  if (!bloc) {
    erreurs.push(`${WEB_ECRAN} : l'étiquette « back » de l'écran de lecture est introuvable.`);
    return null;
  }
  return bloc[1];
})();

if (cleSwift && cleWeb && cleSwift !== cleWeb) {
  erreurs.push(
    `bouton de fin de lecture : iOS affiche « ${cleSwift} », le web affiche « ${cleWeb} ». ` +
      "C'est le même contrôle sur le même écran : deux clés, ce sont deux textes qu'Aïda " +
      'doit penser à changer ensemble, et elle ne peut pas le savoir. ' +
      '(Défaut D1 de docs/ios/audit-i4.md : iOS portait courses.title, le TITRE de ' +
      "l'onglet, sur un bouton.)",
  );
}

/** Un titre d'écran n'étiquette pas un bouton. */
if (cleSwift === 'courses.title' || cleWeb === 'courses.title') {
  erreurs.push(
    "bouton de fin de lecture : « courses.title » est le titre de l'onglet « Cours » et " +
      "l'étiquette du bouton d'entrée sur l'accueil. L'employer ici empêche Aïda de " +
      "renommer l'un sans renommer les autres, et un bouton doit dire ce qu'il FAIT.",
  );
}

// ---------------------------------------------------------------------------

if (erreurs.length > 0) {
  console.error('\nBARRIÈRE « lecture-parité » : ' + erreurs.length + ' écart(s).\n');
  for (const erreur of erreurs) console.error('  • ' + erreur + '\n');
  process.exit(1);
}

console.log('Barrière « lecture-parité » : les bornes, les crans, les pas, les défauts et la');
console.log('clé du bouton de fin de lecture concordent entre la fonction SQL, le web, iOS et');
console.log("Android — qui, lui, ne borne rien, et c'est vérifié aussi.");
