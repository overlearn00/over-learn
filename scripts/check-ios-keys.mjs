#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI EMPÊCHE UN ÉCRAN DE PARTIR MUET.
 *
 * Décision d'Ibrahima du 2026-12-07 : « a Release build must never show an
 * empty title ». Le traducteur rend la CLÉ en DEBUG et une CHAÎNE VIDE en
 * Release — un identifiant technique n'a rien à faire sous les yeux d'un
 * parent. Mais la chaîne vide a un défaut : elle ne se voit pas. Trois écrans
 * de la phase I2 sont partis muets sans que personne ne le remarque, dont
 * celui des licences, que l'OFL nous impose d'afficher.
 *
 * Ce script ferme le trou à la SOURCE : si une clé citée par le code iOS n'est
 * pas dans le repli français généré, il ÉCHOUE. Pas un avertissement dans un
 * journal que personne ne lit : un code de sortie non nul, dans `pnpm guards`,
 * donc dans `pnpm verify`, donc dans le travail `quality` de la CI.
 *
 * CE QU'IL NE FAIT PAS, ET POURQUOI C'EST VOULU.
 *
 * 1. Il ne parle ni à la base ni au réseau. Il lit le repli GÉNÉRÉ, qui est la
 *    photo de la base commitée dans le dépôt : la barrière tourne donc sur une
 *    machine hors ligne, et dans une CI Linux, en quelques secondes.
 * 2. Il n'invente aucun texte de remplacement. Une clé qui manque est une clé
 *    à écrire en base, pas une phrase à coder en dur — c'est exactement le
 *    défaut que ce projet refuse.
 *
 * LES CLÉS FABRIQUÉES À L'EXÉCUTION sont le point où ce genre de barrière rate
 * sa cible. `OverlearnErrorKeys` construit `error.<code>` par interpolation :
 * une lecture purement textuelle ne verrait pas ces clés, ou crierait sur une
 * chaîne à trous. Elles sont donc DÉCLARÉES dans `apps/ios/cles-dynamiques.json`
 * avec leur raison, et la déclaration est vérifiée elle aussi : un préfixe qui
 * ne correspond à aucune clé réelle fait échouer la barrière, parce qu'un
 * préfixe mort couvrirait n'importe quoi. Et une chaîne à trous qui ne commence
 * par AUCUN préfixe déclaré la fait échouer également — sans quoi il suffirait
 * d'écrire une clé par interpolation pour sortir de la surveillance.
 *
 * Usage : node scripts/check-ios-keys.mjs
 */
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
/**
 * LE REPLI QUI COMPTE EST CELUI QUE L'APPLICATION EMBARQUE.
 *
 * Il y a deux exemplaires du repli français : celui du paquet partagé
 * (`packages/i18n`) et celui des ressources d'`OverlearnKit`. Le second est le
 * seul que l'application lit à l'exécution, donc le seul qui puisse laisser un
 * écran muet — une barrière doit mesurer la chose qu'elle protège, pas sa
 * copie.
 *
 * Les deux sont tenus égaux par `pnpm ios:sync`, mais le travail `quality` de
 * la CI n'appelle que `pnpm guards`. Cette barrière vérifie donc elle-même
 * l'égalité : sans cela, sa garantie reposerait en CI sur une hypothèse que
 * rien ne contrôle, et un exemplaire iOS périmé passerait au vert.
 */
const REPLI = path.join(
  racine,
  'apps/ios/OverlearnKit/Sources/OverlearnKit/Resources/fallback.fr.json',
);
const REPLI_PARTAGE = path.join(racine, 'packages/i18n/fallback.fr.json');
const DECLARATION = path.join(racine, 'apps/ios/cles-dynamiques.json');
const SOURCES = ['apps/ios/Overlearn', 'apps/ios/OverlearnKit/Sources'];

/**
 * LA RÈGLE EST INVERSÉE, ET C'EST TOUT LE SUJET.
 *
 * La première version cherchait des chaînes qui RESSEMBLENT à une clé. Un
 * relecteur l'a traversée avec cinq écritures, sortie 0 et compte inchangé :
 * interpolation en tête (`"\(famille).titre.x"`), concaténation
 * (`"licences" + ".chapeau.x"`), interpolation après un segment sans point,
 * majuscule initiale, et `_` dans le premier segment. Aucune n'a même été VUE.
 *
 * Chercher ce qui ressemble à une clé, c'est accepter d'avance tout ce qui n'y
 * ressemble pas. On part donc désormais des ENDROITS QUI CONSOMMENT une clé —
 * ils sont peu nombreux et on les connaît — et on exige de chacun que son
 * argument soit vérifiable :
 *
 *   - un littéral simple          -> il doit exister dans le repli ;
 *   - une chaîne interpolée       -> son préfixe doit être déclaré ;
 *   - une concaténation (`+`)     -> REFUSÉE, toujours : rien ne la suit ;
 *   - un identifiant (variable)   -> il doit être déclaré, avec sa raison.
 *
 * Une écriture nouvelle ne passe donc plus inaperçue : elle tombe dans le
 * dernier cas et réclame une déclaration.
 */
/**
 * LA RÈGLE DE FORME RESTE, ELLE N'EST PAS REMPLACÉE.
 *
 * L'inversion décrite ci-dessous ajoute ; elle ne retire rien. La retirer
 * perdrait les TABLES DE CLÉS — `ErrorKeys.swift` écrit
 * `static let generic = "error.generic"` et une table `authCodes` entière, qui
 * ne sont pas des sites d'appel. Une barrière qui ne regarderait que les
 * appels laisserait partir une table entière de clés inexistantes.
 */
const FORME_DE_CLE = /"([a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9_]+)+)"/g;
/** Une chaîne à trous écrite hors d'un site d'appel : `"error.\(code)"`. */
const CLE_FABRIQUEE = /"([a-z][A-Za-z0-9.]*)\\\(/g;

const CONSOMMATEURS = [
  { motif: /\btranslator\s*\(/g, quoi: 'translator(…)' },
  // L'étiquette d'un argument NOMMÉ, et rien d'autre : elle suit forcément une
  // parenthèse ouvrante ou une virgule. Sans cette ancre, `publishableKey:` et
  // le `:` d'un ternaire étaient lus comme des arguments de clé — deux cris
  // pour du code juste.
  {
    motif:
      /(?<=[(,]\s*)(?:key|titleKey|introKey|errorKey|noticeKey|reasonKey|labelKey|statusKey)\s*:\s*/g,
    quoi: 'argument de clé',
  },
];

/** Les arguments qui ne sont pas une clé et qu'il ne faut pas réclamer. */
const PAS_UN_ARGUMENT = new Set(['nil', 'key', 'self.key', 'Self.key']);

/**
 * Lit un littéral de chaîne Swift à partir du guillemet ouvrant, en respectant
 * les échappements et les interpolations imbriquées. Rend le texte et s'il est
 * interpolé. Une expression régulière s'arrêterait au premier `"` venu, donc
 * au milieu d'une interpolation qui en contient un.
 */
function litteralSwift(source, debut) {
  let i = debut + 1;
  let texte = '';
  let interpole = false;
  while (i < source.length) {
    const c = source[i];
    if (c === '\\') {
      if (source[i + 1] === '(') {
        interpole = true;
        let profondeur = 1;
        i += 2;
        while (i < source.length && profondeur > 0) {
          if (source[i] === '(') profondeur += 1;
          else if (source[i] === ')') profondeur -= 1;
          i += 1;
        }
        texte += '\u0000';
        continue;
      }
      i += 2;
      continue;
    }
    if (c === '"') return { texte, interpole, fin: i + 1 };
    texte += c;
    i += 1;
  }
  return null;
}

/** Lit une expression d'argument jusqu'à la virgule ou la parenthèse de fin. */
function expression(source, debut) {
  let i = debut;
  let profondeur = 0;
  let texte = '';
  while (i < source.length) {
    const c = source[i];
    if (c === '(' || c === '[') profondeur += 1;
    else if (c === ')' || c === ']') {
      if (profondeur === 0) break;
      profondeur -= 1;
    } else if (c === ',' && profondeur === 0) break;
    // PAS D'ARRÊT À LA FIN DE LIGNE : un ternaire s'écrit souvent sur deux
    // lignes, la condition puis les branches. S'arrêter au saut de ligne ne
    // lisait que la condition — d'où un cri sur « canceled », qui est un
    // statut comparé, pas une clé. La parenthèse fermante de l'appel suffit à
    // borner, puisqu'on compte la profondeur.
    texte += c;
    i += 1;
  }
  return texte.trim();
}

/**
 * LES FICHIERS GÉNÉRÉS SONT HORS CHAMP, ET L'EXCLUSION SE FAIT PAR CHEMIN.
 *
 * `Tokens.swift` est produit par `pnpm tokens:build` et ses littéraux
 * (`surface.page`, `avatar.skin.1`) sont des NOMS DE TOKENS, pas des clés de
 * texte. Sans cette exclusion la barrière criait soixante fois à tort au
 * premier essai — et une barrière qui crie à tort est une barrière que
 * quelqu'un désactive.
 *
 * ELLE NE CROIT PLUS CE QUE LE FICHIER DIT DE LUI-MÊME. La première version
 * reconnaissait l'en-tête `// GÉNÉRÉ depuis … — ne pas éditer.`. Un relecteur
 * l'a contournée en une ligne : coller cet en-tête en tête d'une vue écrite à
 * la main la sortait de la surveillance, et rien ne vérifiait qu'un générateur
 * l'avait réellement produite. **Un garde qui croit ce que le gardé déclare
 * n'est pas un garde.**
 *
 * La liste ci-dessous est donc fermée, et elle est vérifiée : un chemin déclaré
 * qui n'existe pas fait échouer la barrière, pour qu'une exclusion ne survive
 * pas au fichier qu'elle couvrait.
 */
const GENERES = ['apps/ios/OverlearnKit/Sources/OverlearnKit/Tokens/Tokens.swift'];

function fichiersSwift(dossier) {
  const trouves = [];
  for (const entree of readdirSync(dossier)) {
    const complet = path.join(dossier, entree);
    if (statSync(complet).isDirectory()) {
      trouves.push(...fichiersSwift(complet));
    } else if (entree.endsWith('.swift')) {
      trouves.push(complet);
    }
  }
  return trouves;
}

const repliBrut = readFileSync(REPLI, 'utf8');
const repli = JSON.parse(repliBrut);
const declaration = JSON.parse(readFileSync(DECLARATION, 'utf8'));
const prefixes = declaration.prefixesDynamiques ?? [];
const pasDesCles = new Set((declaration.pasDesCles ?? []).map((entree) => entree.valeur));

const fautes = [];

// 0. LES DEUX EXEMPLAIRES DU REPLI DOIVENT ÊTRE LE MÊME TEXTE. L'application
//    lit celui des ressources, le web celui du paquet ; s'ils divergent, un
//    écran peut partir muet alors que le repli partagé, lui, porte la clé.
if (repliBrut !== readFileSync(REPLI_PARTAGE, 'utf8')) {
  fautes.push(
    `les deux exemplaires du repli français diffèrent : ` +
      `${path.relative(racine, REPLI)} n'est pas ${path.relative(racine, REPLI_PARTAGE)}. ` +
      `C'est celui des ressources que l'application embarque — relancer pnpm i18n:pull, ` +
      `qui écrit les deux depuis la base.`,
  );
}

// 1. LA DÉCLARATION D'ABORD. Un préfixe mort, une exception sans raison : la
//    barrière se vide d'elle-même si on ne regarde pas son propre fichier.
for (const entree of prefixes) {
  if (!entree.prefixe || !entree.pourquoi || !entree.fabriquePar) {
    fautes.push(
      `cles-dynamiques.json : un préfixe sans prefixe, fabriquePar ou pourquoi (${JSON.stringify(entree)})`,
    );
    continue;
  }

  // CHAQUE VALEUR POSSIBLE EST VÉRIFIÉE, pas seulement le préfixe. Un préfixe
  // seul ne garantit rien : « error. » serait satisfait par une unique clé
  // `error.generic` pendant qu'un OL067 ajouté la veille partirait muet. Les
  // valeurs viennent soit d'une liste écrite ici, soit — et c'est le cas des
  // codes d'erreur — des littéraux d'un symbole du code lui-même, pour que la
  // liste ne puisse pas vieillir à côté de lui.
  let valeurs = entree.valeurs ?? [];
  if (entree.valeursDepuis) {
    const { fichier, symbole } = entree.valeursDepuis;
    const source = readFileSync(path.join(racine, fichier), 'utf8');
    const bloc = source.match(new RegExp(`${symbole}[^=]*=\\s*\\[([\\s\\S]*?)\\]`));
    if (!bloc) {
      fautes.push(
        `cles-dynamiques.json : le symbole « ${symbole} » est introuvable dans ${fichier}. ` +
          `Il a été renommé ou supprimé : la déclaration ne surveille plus rien.`,
      );
      continue;
    }
    valeurs = [...bloc[1].matchAll(/"([^"]+)"/g)].map(([, valeur]) => valeur);
  }

  if (valeurs.length === 0) {
    fautes.push(
      `cles-dynamiques.json : le préfixe « ${entree.prefixe} » ne déclare aucune valeur. ` +
        `Un préfixe sans valeurs couvre n'importe quoi.`,
    );
    continue;
  }

  for (const valeur of valeurs) {
    const cle = `${entree.prefixe}${valeur}`;
    if (!(cle in repli)) {
      fautes.push(
        `${entree.fabriquePar} peut fabriquer « ${cle} », qui n'existe pas dans le repli français. ` +
          `Ce refus s'afficherait vide. L'écrire en base puis relancer pnpm i18n:pull.`,
      );
    }
  }
}
for (const entree of declaration.pasDesCles ?? []) {
  if (!entree.valeur || !entree.pourquoi) {
    fautes.push(
      `cles-dynamiques.json : une exception sans valeur ou sans pourquoi (${JSON.stringify(entree)})`,
    );
  }
}

// ----------------------------------------------------- LES CLÉS ATTENDUES
//
// Le contenu est écrit par Aïda depuis l'administration : aucun déploiement
// n'ajoute une ligne à `ui_strings`. Un écran peut donc être prêt à dire
// quelque chose de plus juste que ce que la base sait encore dire — c'est le
// cas d'`error.offline`, qui remplacera « Quelque chose n'a pas fonctionné »
// phrase qui ne fait pas porter une panne de réseau à un enfant.
//
// Une clé attendue n'affaiblit PAS la garantie de cette barrière, et c'est la
// condition pour qu'elle existe : le code la demande avec un repli explicite
// (`translator(cle, orElse: repli)`), et ce repli, lui, doit être dans le
// fichier français. L'écran ne part donc jamais muet, même le jour où personne
// ne se souvient de cette liste.
//
// Trois contrôles, et le troisième est celui qui empêche ce fichier de
// pourrir : une clé attendue qui est ARRIVÉE en base doit être retirée d'ici,
// sinon la déclaration survit à son besoin et couvre une clé que plus personne
// ne surveille.
// LA TABLE SWIFT ET CETTE DÉCLARATION DISENT LA MÊME CHOSE, ou la barrière
// échoue. `OverlearnErrorKeys.awaited` est ce que l'application LIT à
// l'exécution pour choisir le repli ; ce fichier est ce que la barrière
// surveille. Deux listes qui peuvent diverger n'en font aucune.
const sourceAwaited = readFileSync(
  path.join(racine, 'apps/ios/OverlearnKit/Sources/OverlearnKit/API/ErrorKeys.swift'),
  'utf8',
);
const blocAwaited = sourceAwaited.match(/awaited:\s*\[String:\s*String\]\s*=\s*\[([\s\S]*?)\]/);
const tableSwift = new Map(
  blocAwaited
    ? [...blocAwaited[1].matchAll(/"([^"]+)"\s*:\s*"([^"]+)"/g)].map(([, cle, vers]) => [cle, vers])
    : [],
);
if (!blocAwaited) {
  fautes.push(
    `ErrorKeys.swift : la table « awaited » est introuvable. Elle a été renommée ou ` +
      `réécrite autrement : la barrière ne peut plus vérifier que le code et ` +
      `cles-dynamiques.json disent la même chose.`,
  );
}

const clesAttendues = new Map();
for (const entree of declaration.clesAttendues ?? []) {
  if (!entree.cle || !entree.repli || !entree.pourquoi) {
    fautes.push(
      `cles-dynamiques.json : une clé attendue sans clé, sans repli ou sans pourquoi ` +
        `(${JSON.stringify(entree)})`,
    );
    continue;
  }
  if (!(entree.repli in repli)) {
    fautes.push(
      `cles-dynamiques.json : la clé attendue « ${entree.cle} » se replie sur ` +
        `« ${entree.repli} », qui n'existe pas dans le repli français. L'écran partirait ` +
        `muet le jour où la première manque — c'est-à-dire aujourd'hui.`,
    );
    continue;
  }
  if (entree.cle in repli) {
    fautes.push(
      `cles-dynamiques.json : la clé attendue « ${entree.cle} » EXISTE maintenant dans le ` +
        `repli français. Aïda l'a écrite : retirer cette entrée, et remplacer son appel par ` +
        `un translator() ordinaire — une déclaration qui survit à son besoin couvre une clé ` +
        `que plus personne ne surveille.`,
    );
    continue;
  }
  if (blocAwaited && tableSwift.get(entree.cle) !== entree.repli) {
    fautes.push(
      `cles-dynamiques.json : « ${entree.cle} » se replie ici sur « ${entree.repli} », ` +
        `mais OverlearnErrorKeys.awaited dit « ${tableSwift.get(entree.cle) ?? 'rien'} ». ` +
        `C'est la table Swift que l'application lit : les deux doivent dire la même chose.`,
    );
  }
  clesAttendues.set(entree.cle, entree.repli);
}
for (const [cle, vers] of tableSwift) {
  if (!clesAttendues.has(cle)) {
    fautes.push(
      `ErrorKeys.swift : « ${cle} » → « ${vers} » est dans la table awaited mais n'est ` +
        `déclarée nulle part dans cles-dynamiques.json. Une clé repliée en silence ne ` +
        `serait surveillée par personne.`,
    );
  }
}

// 2. LE CODE. Les clés citées en clair doivent exister ; les clés fabriquées
//    doivent tomber sous un préfixe déclaré.
// Les deux passes se recoupent : on compte des CLÉS DISTINCTES, pas des
// occurrences, sinon le chiffre double sans que rien n'ait été vérifié de plus.
const litterales = new Set();
const sitesVerifies = { forme: 0, appels: 0 };
let fabriquees = 0;
const generesIgnores = [];

/**
 * Vérifie un littéral de clé, interpolé ou non. Sert aussi bien à l'argument
 * direct qu'aux branches d'un ternaire : `translator(c ? "a.b" : "a.c")` cite
 * DEUX clés, et les deux doivent exister.
 */
function verifierLitteral(lu, relatif) {
  if (lu.interpole) {
    const prefixe = lu.texte.split('\u0000')[0];
    fabriquees += 1;
    if (!prefixes.some((entree) => prefixe.startsWith(entree.prefixe))) {
      fautes.push(
        `${relatif} : la clé fabriquée « ${prefixe}… » ne tombe sous aucun préfixe déclaré. ` +
          `L'ajouter à apps/ios/cles-dynamiques.json avec ce qui la fabrique et pourquoi. ` +
          `Une interpolation EN TÊTE de clé (« \\(x).suite ») n'a pas de préfixe du tout : ` +
          `elle ne peut pas être surveillée, elle se réécrit.`,
      );
    }
    return;
  }
  if (pasDesCles.has(lu.texte)) return;
  litterales.add(lu.texte);
  sitesVerifies.appels += 1;
  // Une clé ATTENDUE est déclarée et repliée : son absence du fichier français
  // est l'état normal, et c'est la boucle ci-dessus qui en répond.
  if (clesAttendues.has(lu.texte)) return;
  if (!(lu.texte in repli)) {
    fautes.push(
      `${relatif} : la clé « ${lu.texte} » n'existe pas dans le repli français. L'écran ` +
        `partirait muet en Release. L'écrire en base puis relancer pnpm i18n:pull, ou — si ` +
        `ce n'est pas une clé — la déclarer dans apps/ios/cles-dynamiques.json avec sa raison.`,
    );
  }
}

/**
 * Les littéraux d'une expression — les BRANCHES d'un ternaire, pas sa
 * condition. `access.status == "canceled" ? "billing.a" : "billing.b"` cite
 * deux clés et compare une troisième chaîne qui n'en est pas une : réclamer
 * « canceled » en base serait un cri sur du code juste.
 */
function litterauxDe(expr) {
  const trouves = [];
  const point = expr.indexOf('?');
  let i = point >= 0 ? point + 1 : 0;
  while (i < expr.length) {
    if (expr[i] === '"') {
      const lu = litteralSwift(expr, i);
      if (!lu) break;
      trouves.push(lu);
      i = lu.fin;
      continue;
    }
    i += 1;
  }
  return trouves;
}

const indirections = new Map(
  (declaration.indirections ?? []).map((entree) => [entree.identifiant, entree]),
);
const indirectionsVues = new Set();
let concatenations = 0;

/** Un type dans une signature (`key: String`), pas un argument. */
const EST_UN_TYPE = /^[A-Z][A-Za-z0-9]*\??$/;
/** Le dernier segment d'une expression : `store.errorKey` -> `errorKey`. */
const dernierSegment = (expr) => expr.split('.').pop();

for (const dossier of SOURCES) {
  for (const fichier of fichiersSwift(path.join(racine, dossier))) {
    const relatif = path.relative(racine, fichier);
    if (GENERES.includes(relatif)) {
      generesIgnores.push(path.basename(fichier));
      continue;
    }
    const source = readFileSync(fichier, 'utf8');

    // Passe 1 : la FORME, partout dans le fichier — les tables de clés.
    for (const [, cle] of source.matchAll(FORME_DE_CLE)) {
      if (pasDesCles.has(cle)) continue;
      litterales.add(cle);
      sitesVerifies.forme += 1;
      // Même règle que pour les sites d'appel : une clé attendue est déclarée
      // avec son repli, et c'est la passe 1 qui en répond.
      if (clesAttendues.has(cle)) continue;
      if (!(cle in repli)) {
        fautes.push(
          `${relatif} : la clé « ${cle} » n'existe pas dans le repli français. L'écran ` +
            `partirait muet en Release. L'écrire en base puis relancer pnpm i18n:pull, ou ` +
            `— si ce n'est pas une clé — la déclarer dans apps/ios/cles-dynamiques.json.`,
        );
      }
    }
    for (const [, debut] of source.matchAll(CLE_FABRIQUEE)) {
      if (!debut.includes('.')) continue;
      fabriquees += 1;
      if (!prefixes.some((entree) => debut.startsWith(entree.prefixe))) {
        fautes.push(
          `${relatif} : la clé fabriquée « ${debut}… » ne tombe sous aucun préfixe déclaré.`,
        );
      }
    }

    // Passe 2 : les SITES D'APPEL — ce que la forme ne peut pas voir.
    for (const { motif } of CONSOMMATEURS) {
      motif.lastIndex = 0;
      let trouve;
      while ((trouve = motif.exec(source)) !== null) {
        let i = trouve.index + trouve[0].length;
        while (i < source.length && /\s/.test(source[i])) i += 1;

        // 1. UN LITTÉRAL. Interpolé ou non, on le lit en entier.
        if (source[i] === '"') {
          const lu = litteralSwift(source, i);
          if (lu) verifierLitteral(lu, relatif);
          continue;
        }

        // 2. UNE EXPRESSION. Type, concaténation, ou identifiant.
        const expr = expression(source, i);
        if (!expr || PAS_UN_ARGUMENT.has(expr) || EST_UN_TYPE.test(expr)) continue;

        if (expr.includes('+')) {
          concatenations += 1;
          fautes.push(
            `${relatif} : clé assemblée par concaténation (« ${expr} »). Une clé se cite ` +
              `EN ENTIER, ou s'interpole sous un préfixe déclaré — jamais par « + », parce ` +
              `qu'aucune des deux vérifications ne peut la suivre.`,
          );
          continue;
        }

        // UN TERNAIRE DE LITTÉRAUX cite des clés vérifiables : on les vérifie,
        // toutes, plutôt que d'exiger une déclaration pour une forme qui n'en
        // a pas besoin. Réclamer une déclaration ici ferait crier la barrière
        // sur du code juste — et c'est ainsi qu'on finit par la désactiver.
        const cites = litterauxDe(expr);
        if (cites.length > 0) {
          for (const lu of cites) verifierLitteral(lu, relatif);
          continue;
        }

        const nom = dernierSegment(expr);
        // Un identifiant déclaré « ce n'est pas une clé » : une entrée de
        // l'Info.plist, du Trousseau, de UserDefaults. Chacune porte sa raison
        // dans le fichier de déclaration.
        if (pasDesCles.has(expr) || pasDesCles.has(nom)) continue;
        if (indirections.has(nom)) {
          indirectionsVues.add(nom);
          continue;
        }
        fautes.push(
          `${relatif} : la clé vient de « ${expr} », que la barrière ne peut pas suivre. ` +
            `Déclarer « ${nom} » dans apps/ios/cles-dynamiques.json (indirections) avec ce ` +
            `qui le produit et pourquoi c'est vérifiable ailleurs.`,
        );
      }
    }
  }
}

// Une exclusion morte couvre n'importe quoi : les deux listes sont vérifiées.
for (const chemin of GENERES) {
  if (!existsSync(path.join(racine, chemin))) {
    fautes.push(
      `apps/ios/… : le fichier généré déclaré « ${chemin} » n'existe pas. Une exclusion ` +
        `qui survit à son fichier couvrirait le prochain fichier portant ce nom.`,
    );
  }
}
for (const [nom] of indirections) {
  if (!indirectionsVues.has(nom)) {
    fautes.push(
      `apps/ios/cles-dynamiques.json : l'indirection « ${nom} » n'est employée nulle part. ` +
        `Une déclaration morte est une porte ouverte que personne ne saura refermer.`,
    );
  }
}

if (fautes.length > 0) {
  console.error('Barrière « clés iOS » : la construction échoue.\n');
  for (const faute of fautes) console.error(`  ✗ ${faute}`);
  console.error(
    `\n${fautes.length} problème(s). Aucun texte de remplacement n'est inventé : une clé manquante s'écrit en base.`,
  );
  process.exit(1);
}

const ignores =
  generesIgnores.length > 0
    ? ` ${generesIgnores.length} fichier(s) généré(s) ignoré(s) : ${generesIgnores.sort().join(', ')}.`
    : ' Aucun fichier généré ignoré.';

// Les clés attendues sont DITES À CHAQUE EXÉCUTION, et non comptées en
// silence : c'est la liste de travail d'Aïda, et elle doit se voir dans le
// journal de la CI sans qu'on aille la chercher.
const attendues =
  clesAttendues.size > 0
    ? ` ${clesAttendues.size} clé(s) attendue(s) de la base, repliées en attendant : ` +
      `${[...clesAttendues].map(([cle, vers]) => `${cle} → ${vers}`).join(', ')}.`
    : '';

console.log(
  `Barrière « clés iOS » : ${litterales.size} clés distinctes (${sitesVerifies.forme} littéraux de forme, ` +
    `${sitesVerifies.appels} arguments de site d'appel) et ${fabriquees} clés fabriquées, ` +
    `toutes couvertes par le repli embarqué (${Object.keys(repli).length} textes), ` +
    `identique à celui du paquet partagé.${attendues}${ignores}`,
);
