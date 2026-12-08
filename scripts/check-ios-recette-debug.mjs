#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI GARDE LA CONNEXION AUTOMATIQUE DE RECETTE SOUS `#if DEBUG`.
 *
 * Le chemin A de `docs/ios/recette-compte-ephemere.md` donne à l'application
 * une connexion automatique : trois variables d'environnement posées par
 * `scripts/recette-ios.sh`, et l'application démarre déjà connectée, sans que
 * personne ne tape rien. Le document le dit sans détour : « un chemin de
 * connexion automatique est une porte dérobée s'il s'échappe ».
 *
 * `#if DEBUG` se perd par accident, pas par malveillance : un `#endif` de trop
 * retiré en résolvant un conflit suffit, et rien ne change à l'écran tant que
 * les variables sont absentes. Personne ne le verrait.
 *
 * UNE BARRIÈRE QU'ON CONTOURNE EST PIRE QUE PAS DE BARRIÈRE : ELLE RASSURE.
 * La première version de ce fichier se laissait ouvrir de deux façons, toutes
 * deux reproduites sur l'arbre réel le 2026-12-08 par une relecture neuve :
 *
 *   1. `#else // Release` n'était pas reconnu — le `#else` était comparé en
 *      texte EXACT. La branche Release passait pour protégée, et la barrière
 *      sortait 0 pendant que le symbole fuyait ;
 *   2. un `#if DEBUG` écrit DANS une chaîne Swift multi-lignes ou dans un
 *      commentaire était lu comme une vraie directive. Une fausse ouverture
 *      suffisait à faire passer pour protégé du code qui ne l'était pas.
 *
 * D'où la forme actuelle, en DEUX PASSES. On neutralise d'abord commentaires
 * et littéraux de chaîne par un vrai parcours lexical du fichier, PUIS on lit
 * les directives sur ce qui reste. Les deux cas ci-dessus sont gardés comme
 * ÉPREUVES (`EPREUVES` plus bas) et rejoués à chaque exécution : si la barrière
 * cesse de les attraper, elle échoue avant même de regarder le dépôt.
 *
 * CE QU'ELLE CONTRÔLE
 *   - toute mention d'un symbole surveillé, dans un fichier Swift d'`apps/ios`,
 *     doit être dans une branche `#if DEBUG` ACTIVE. Le `#else` d'un
 *     `#if DEBUG` compte comme DEHORS : il est compilé en Release ;
 *   - toute lecture de l'environnement du processus dans le code EXPÉDIÉ
 *     (l'application et le paquet, pas les cibles de test) doit l'être aussi.
 *     C'est ce qui ferme la reconstruction par morceaux : `"OL_RECETTE_" +
 *     "EMAIL"` n'est plus un symbole surveillé, mais il faut bien lire
 *     l'environnement pour s'en servir.
 *
 * CE QU'ELLE NE CONTRÔLE PAS, et qui est tenu ailleurs : que les gardes
 * d'exécution (forme de l'adresse, référence du projet attendu) soient justes.
 * C'est le travail de `RecetteSignInTests`, qui met chacun en défaut.
 *
 * Usage : node scripts/check-ios-recette-debug.mjs
 */
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
const source = path.join(racine, 'apps', 'ios');

/**
 * LES SYMBOLES SURVEILLÉS.
 *
 * `OL_RECETTE` et non `OL_RECETTE_EMAIL` : la sous-chaîne attrape aussi
 * `"OL_RECETTE_" + "EMAIL"`, qui échappait à la liste des noms complets.
 */
const SURVEILLES = ['OL_RECETTE', 'RecetteAutoSignIn', 'RecetteCredentials', 'OLRecetteProjectRef'];

/** La lecture de l'environnement du processus, sous ses deux écritures. */
const LECTURES_ENVIRONNEMENT = [/ProcessInfo[\s\S]{0,40}?\.environment\b/, /\bgetenv\s*\(/];

/**
 * LES RACINES DE COMPILATION, et elles seules.
 *
 * La version d'avant sautait tout dossier PORTANT ces noms, à n'importe quelle
 * profondeur : `apps/ios/Overlearn/DerivedData/Fuite.swift` n'était jamais lu.
 * Un chemin relatif exact ne se laisse pas imiter par un dossier bien nommé.
 */
const RACINES_IGNOREES = [
  'apps/ios/.build',
  'apps/ios/.swiftpm',
  'apps/ios/DerivedData',
  'apps/ios/Overlearn.xcodeproj',
  'apps/ios/OverlearnKit/.build',
  'apps/ios/OverlearnKit/.swiftpm',
];

/**
 * LES CIBLES DE TEST, exemptées de la seule règle « lecture d'environnement ».
 *
 * `OverlearnUITests/CaptureScreens.swift` lit `OL_CAPTURE` hors `#if DEBUG`, et
 * c'est juste : un paquet de test ne part JAMAIS dans l'application qu'une
 * famille installe, et XCUITest ne s'exécute qu'en Debug. L'exemption ne porte
 * QUE sur cette règle : les symboles surveillés, eux, restent exigés sous
 * `#if DEBUG` jusque dans les tests — sinon la barrière mentirait sur ce
 * qu'elle couvre.
 */
const CIBLES_DE_TEST = ['apps/ios/OverlearnUITests/', 'apps/ios/OverlearnKit/Tests/'];

/**
 * LE PARCOURS LEXICAL : commentaires et chaînes, neutralisés.
 *
 * Rend DEUX vues du fichier, de mêmes lignes et mêmes colonnes, chaque
 * caractère neutralisé devenant une espace :
 *
 *   - `directives` : commentaires ET contenu des chaînes effacés. C'est là
 *     qu'on lit `#if` / `#else` / `#endif`, donc un `#if DEBUG` écrit dans une
 *     chaîne ou un commentaire n'existe tout simplement plus ;
 *   - `code` : commentaires effacés, CHAÎNES GARDÉES. C'est là qu'on cherche
 *     les symboles, parce qu'un nom de variable d'environnement vit justement
 *     dans une chaîne — tandis qu'une mention dans un commentaire ne compile
 *     rien et ne doit pas faire échouer la barrière.
 *
 * Swift traité : commentaires de ligne, commentaires de bloc IMBRICABLES,
 * chaînes simples et multi-lignes, et les chaînes
 * brutes `#"…"#` / `#"""…"""#` à nombre de dièses quelconque. Les dièses sont
 * le point délicat : `#` ouvre aussi une directive, donc on ne bascule en
 * chaîne brute que si la suite de dièses est suivie d'un guillemet.
 */
function neutraliser(contenu) {
  const directives = [];
  const code = [];
  let etat = 'code';
  let profondeurBloc = 0;
  let dieses = 0;

  const ecrire = (caractere, dansDirectives, dansCode) => {
    directives.push(dansDirectives ? caractere : caractere === '\n' ? '\n' : ' ');
    code.push(dansCode ? caractere : caractere === '\n' ? '\n' : ' ');
  };

  for (let i = 0; i < contenu.length; i += 1) {
    const c = contenu[i];
    const suite = contenu.slice(i);

    if (etat === 'code') {
      if (suite.startsWith('//')) {
        etat = 'commentaireLigne';
        ecrire(c, false, false);
        continue;
      }
      if (suite.startsWith('/*')) {
        etat = 'commentaireBloc';
        profondeurBloc = 1;
        ecrire(c, false, false);
        i += 1;
        ecrire('*', false, false);
        continue;
      }
      // Une chaîne BRUTE : des dièses, puis un guillemet. Sans guillemet, la
      // suite de dièses est une directive ou un `#selector`, et on reste dans
      // le code.
      if (c === '#') {
        let n = 0;
        while (contenu[i + n] === '#') n += 1;
        if (contenu[i + n] === '"') {
          dieses = n;
          const triple = contenu.slice(i + n, i + n + 3) === '"""';
          etat = triple ? 'chaineBruteMulti' : 'chaineBrute';
          const longueur = n + (triple ? 3 : 1);
          for (let k = 0; k < longueur; k += 1) ecrire(contenu[i + k], false, true);
          i += longueur - 1;
          continue;
        }
      }
      if (suite.startsWith('"""')) {
        etat = 'chaineMulti';
        ecrire('"', false, true);
        ecrire('"', false, true);
        ecrire('"', false, true);
        i += 2;
        continue;
      }
      if (c === '"') {
        etat = 'chaine';
        ecrire(c, false, true);
        continue;
      }
      ecrire(c, true, true);
      continue;
    }

    if (etat === 'commentaireLigne') {
      if (c === '\n') etat = 'code';
      ecrire(c, c === '\n', c === '\n');
      continue;
    }

    if (etat === 'commentaireBloc') {
      // Imbricables en Swift, à la différence du C : `/* /* */ */` est UN
      // commentaire, et compter les ouvertures est la seule façon juste.
      if (suite.startsWith('/*')) {
        profondeurBloc += 1;
        ecrire(c, false, false);
        i += 1;
        ecrire('*', false, false);
        continue;
      }
      if (suite.startsWith('*/')) {
        profondeurBloc -= 1;
        ecrire(c, false, false);
        i += 1;
        ecrire('/', false, false);
        if (profondeurBloc === 0) etat = 'code';
        continue;
      }
      ecrire(c, c === '\n', c === '\n');
      continue;
    }

    if (etat === 'chaine' || etat === 'chaineMulti') {
      if (c === '\\') {
        ecrire(c, false, true);
        i += 1;
        if (i < contenu.length) ecrire(contenu[i], false, contenu[i] !== '\n');
        continue;
      }
      if (etat === 'chaineMulti' && suite.startsWith('"""')) {
        etat = 'code';
        ecrire('"', false, true);
        ecrire('"', false, true);
        ecrire('"', false, true);
        i += 2;
        continue;
      }
      if (etat === 'chaine' && (c === '"' || c === '\n')) {
        // Un saut de ligne ferme une chaîne simple : le fichier ne compile
        // alors pas, mais la barrière ne doit pas partir à la dérive pour
        // autant.
        etat = 'code';
        ecrire(c, c === '\n', true);
        continue;
      }
      ecrire(c, c === '\n', true);
      continue;
    }

    if (etat === 'chaineBrute' || etat === 'chaineBruteMulti') {
      const fin = etat === 'chaineBruteMulti' ? '"""' : '"';
      if (suite.startsWith(fin + '#'.repeat(dieses))) {
        const longueur = fin.length + dieses;
        for (let k = 0; k < longueur; k += 1) ecrire(contenu[i + k], false, true);
        i += longueur - 1;
        etat = 'code';
        continue;
      }
      ecrire(c, c === '\n', true);
      continue;
    }
  }

  return { directives: directives.join('').split('\n'), code: code.join('').split('\n') };
}

/**
 * EST-ON DANS UNE BRANCHE `#if DEBUG` ACTIVE, ligne par ligne ?
 *
 * Une pile, et non un booléen : les `#if` s'imbriquent, et un `#if DEBUG`
 * contenu dans un `#if os(iOS)` protège tout autant.
 *
 * Les directives sont reconnues sur une FRONTIÈRE DE MOT, et la fin de la
 * ligne n'a plus à être vide : `#else // Release` est un `#else`, et c'est par
 * là que la première version se laissait ouvrir.
 */
function lignesProtegees(contenu) {
  const { directives, code } = neutraliser(contenu);
  const protegee = new Array(directives.length).fill(false);
  /** @type {{debug: boolean, dansElse: boolean}[]} */
  const pile = [];

  const actif = () => pile.some((cadre) => cadre.debug && !cadre.dansElse);

  directives.forEach((ligne, index) => {
    const directive = /^\s*#\s*(if|elseif|else|endif)\b(.*)$/.exec(ligne);
    if (directive) {
      const [, mot, reste] = directive;
      if (mot === 'if') {
        // `#if DEBUG` et LUI SEUL. `#if !DEBUG`, `#if DEBUG || X`,
        // `#if DEBUG && X` sont traités comme « pas DEBUG » : ils FERMENT au
        // lieu d'ouvrir. Un doute fait échouer la barrière, il ne l'endort pas.
        pile.push({ debug: reste.trim() === 'DEBUG', dansElse: false });
        return;
      }
      if (mot === 'endif') {
        pile.pop();
        return;
      }
      // `#else` comme `#elseif` : la branche prise n'est plus celle du `#if`
      // d'origine, et aucune de nos conditions ne vaut DEBUG.
      if (pile.length > 0) pile[pile.length - 1].dansElse = true;
      return;
    }
    protegee[index] = actif();
  });

  return { protegee, code, desequilibre: pile.length };
}

/** Les fautes d'un contenu Swift, sans toucher au disque. */
function fautesDe(contenu, relatif, { regleEnvironnement }) {
  const fautes = [];
  const { protegee, code, desequilibre } = lignesProtegees(contenu);

  if (desequilibre > 0) {
    fautes.push(
      `${relatif} : ${desequilibre} directive(s) « #if » jamais refermée(s). ` +
        `Le verdict de cette barrière n'a plus de sens sur un fichier déséquilibré.`,
    );
  }

  code.forEach((ligne, index) => {
    if (protegee[index]) return;
    const symbole = SURVEILLES.find((candidat) => ligne.includes(candidat));
    if (symbole) {
      fautes.push(
        `${relatif}:${index + 1} : « ${symbole} » hors d'un « #if DEBUG » actif.\n` +
          `      ${ligne.trim()}`,
      );
      return;
    }
    if (regleEnvironnement && LECTURES_ENVIRONNEMENT.some((forme) => forme.test(ligne))) {
      fautes.push(
        `${relatif}:${index + 1} : lecture de l'environnement du processus hors d'un ` +
          `« #if DEBUG » actif, dans du code expédié.\n      ${ligne.trim()}`,
      );
    }
  });

  return { fautes, mentions: code.filter((l) => SURVEILLES.some((s) => l.includes(s))).length };
}

/**
 * LES ÉPREUVES : les deux fuites réelles du 2026-12-08, plus ce qui doit
 * continuer de passer.
 *
 * Rejouées À CHAQUE EXÉCUTION, avant de regarder le dépôt. Une barrière qui ne
 * prouve pas qu'elle attrape ce qu'elle prétend attraper est une intention, pas
 * un garde — et celle-ci a rassuré à tort pendant une journée.
 */
const EPREUVES = [
  {
    nom: 'fuite 1 : « #else // Release » n’était pas reconnu',
    doitEchouer: true,
    contenu: [
      '#if DEBUG',
      'let ok = 1',
      '#else // Release',
      'let x = RecetteAutoSignIn.step()',
      '#endif',
    ].join('\n'),
  },
  {
    nom: 'fuite 2 : un « #if DEBUG » écrit dans une chaîne multi-lignes',
    doitEchouer: true,
    contenu: [
      '#if DEBUG',
      '#else',
      'let s = """',
      '#if DEBUG',
      '"""',
      'let x = RecetteAutoSignIn.step()',
      'let t = """',
      '#endif',
      '"""',
      '#endif',
    ].join('\n'),
  },
  {
    nom: 'fuite 3 : le symbole reconstruit par morceaux',
    doitEchouer: true,
    contenu: 'let clef = "OL_RECETTE_" + "EMAIL"',
  },
  {
    nom: 'fuite 4 : une lecture d’environnement hors « #if DEBUG »',
    doitEchouer: true,
    contenu: 'let v = ProcessInfo.processInfo.environment["peu importe"]',
  },
  {
    nom: 'fuite 5 : un « #if DEBUG » écrit dans un commentaire de bloc',
    doitEchouer: true,
    contenu: ['/* #if DEBUG */', 'let x = RecetteAutoSignIn.step()'].join('\n'),
  },
  {
    nom: 'juste : sous « #if DEBUG », avec un commentaire sur la directive',
    doitEchouer: false,
    contenu: ['#if DEBUG // la recette', 'let x = RecetteAutoSignIn.step()', '#endif'].join('\n'),
  },
  {
    nom: 'juste : imbriqué dans un « #if » qui n’est pas DEBUG',
    doitEchouer: false,
    contenu: [
      '#if os(iOS)',
      '#if DEBUG',
      'let x = RecetteAutoSignIn.step()',
      '#endif',
      '#endif',
    ].join('\n'),
  },
  {
    nom: 'juste : le symbole cité dans un commentaire, hors « #if DEBUG »',
    doitEchouer: false,
    contenu: '// RecetteAutoSignIn est décrit dans l’ADR 0066.',
  },
  {
    nom: 'juste : une chaîne brute qui contient « #if DEBUG »',
    doitEchouer: false,
    contenu: ['let s = #"""', '#if DEBUG', '"""#', 'let y = 1'].join('\n'),
  },
];

const echecsDEpreuve = [];
for (const epreuve of EPREUVES) {
  const { fautes } = fautesDe(epreuve.contenu, 'epreuve.swift', { regleEnvironnement: true });
  const aEchoue = fautes.length > 0;
  if (aEchoue !== epreuve.doitEchouer) {
    echecsDEpreuve.push(
      `${epreuve.nom} : attendu ${epreuve.doitEchouer ? 'un refus' : 'un passage'}, ` +
        `obtenu ${aEchoue ? 'un refus' : 'un passage'}.`,
    );
  }
}

if (echecsDEpreuve.length > 0) {
  console.error('Barrière « connexion automatique de recette » : SES PROPRES ÉPREUVES ÉCHOUENT.\n');
  for (const echec of echecsDEpreuve) console.error(`  ✗ ${echec}`);
  console.error(
    "\nLa barrière ne prouve plus qu'elle attrape ce qu'elle prétend attraper : son verdict\n" +
      "sur le dépôt ne vaut rien, et il n'est donc pas rendu.",
  );
  process.exit(1);
}

function fichiersSwift(dossier) {
  const out = [];
  for (const nom of readdirSync(dossier)) {
    const complet = path.join(dossier, nom);
    const relatif = path.relative(racine, complet);
    if (RACINES_IGNOREES.includes(relatif)) continue;
    if (statSync(complet).isDirectory()) {
      out.push(...fichiersSwift(complet));
    } else if (nom.endsWith('.swift')) {
      out.push(complet);
    }
  }
  return out;
}

if (!existsSync(source)) {
  console.error(`Barrière « connexion automatique de recette » : ${source} est introuvable.`);
  process.exit(1);
}

const fautes = [];
let fichiersLus = 0;
let mentions = 0;

for (const fichier of fichiersSwift(source)) {
  const contenu = readFileSync(fichier, 'utf8');
  const relatif = path.relative(racine, fichier).split(path.sep).join('/');
  const estUnTest = CIBLES_DE_TEST.some((prefixe) => relatif.startsWith(prefixe));
  const interessant =
    SURVEILLES.some((symbole) => contenu.includes(symbole)) ||
    (!estUnTest && LECTURES_ENVIRONNEMENT.some((forme) => forme.test(contenu)));
  if (!interessant) continue;

  fichiersLus += 1;
  const resultat = fautesDe(contenu, relatif, { regleEnvironnement: !estUnTest });
  fautes.push(...resultat.fautes);
  mentions += resultat.mentions;
}

if (fautes.length > 0) {
  console.error('Barrière « connexion automatique de recette » : la construction échoue.\n');
  for (const faute of fautes) console.error(`  ✗ ${faute}`);
  console.error(
    `\n${fautes.length} problème(s). Ce chemin connecte l'application SANS QUE PERSONNE NE TAPE RIEN :\n` +
      "hors « #if DEBUG », il existe dans le binaire signé qu'une famille installe. Le « #else »\n" +
      "d'un « #if DEBUG » est DEHORS — il est compilé en Release. Voir le fichier\n" +
      'apps/ios/OverlearnKit/Sources/OverlearnKit/API/RecetteSignIn.swift, et l’ADR 0066.',
  );
  process.exit(1);
}

if (fichiersLus === 0) {
  console.error(
    'Barrière « connexion automatique de recette » : AUCUN fichier ne mentionne les symboles\n' +
      `surveillés (${SURVEILLES.join(', ')}). Une barrière qui ne garde rien ne protège rien :\n` +
      'si le chemin a été retiré, retirer aussi cette barrière et sa ligne de « pnpm guards ».',
  );
  process.exit(1);
}

console.log(
  `Barrière « connexion automatique de recette » : ${EPREUVES.length} épreuves rejouées, ` +
    `${mentions} mention(s) dans ${fichiersLus} fichier(s), toutes sous « #if DEBUG ».`,
);
