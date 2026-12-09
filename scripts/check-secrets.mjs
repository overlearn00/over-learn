#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI REFUSE UN SECRET AVANT QU'IL N'ENTRE DANS LE DÉPÔT.
 *
 * Le 2026-12-09 au soir, le dépôt `overlearn00/over-learn` est passé de privé à
 * public : le quota mensuel d'Actions du plan gratuit était épuisé, et des
 * minutes gratuites valent mieux qu'une facture. L'historique complet avait été
 * fouillé avant la bascule — 3 473 blobs sur 408 commits — et il était propre.
 *
 * Ce qui a changé n'est pas l'état du dépôt, c'est le COÛT DE LA PROCHAINE
 * ERREUR. Sur un dépôt public, une clé commitée par mégarde est moissonnée par
 * des robots en quelques minutes, et la retirer d'un fichier ne la retire pas
 * de l'historique : il faut la révoquer.
 *
 * Les barrières de ce dépôt refusaient une couleur en dur, un texte en dur, une
 * propriété CSS physique, une table sans RLS — et auraient laissé passer une
 * clé d'API. Sur un dépôt public, c'est l'inversion exacte des priorités.
 *
 * Usage :
 *   node scripts/check-secrets.mjs            # tous les fichiers SUIVIS (CI)
 *   node scripts/check-secrets.mjs --staged   # ce qui est dans l'INDEX (hook)
 *
 * ---------------------------------------------------------------------------
 * LA RÈGLE QUI DISTINGUE UNE VRAIE CLÉ D'UNE FAUSSE VALEUR D'ÉPREUVE
 * ---------------------------------------------------------------------------
 *
 * C'est la pièce centrale, et c'est elle qu'un lecteur futur doit comprendre.
 *
 * Ce dépôt contient DÉLIBÉRÉMENT des chaînes en forme de clé. Elles servent à
 * prouver qu'une clé mal formée est refusée, et elles doivent passer :
 *
 *   sb_secret_FAUSSE_VALEUR_D_EPREUVE               scripts/recette-ios.sh
 *   sb_publishable_FAUSSE_VALEUR_D_EPREUVE          scripts/recette-android.sh
 *   sb_publishable_xxx                              ConfigTests.swift
 *   sb_publishable_recette                          ConfigTests.swift
 *   sb_publishable_test                             SignInUITests.swift
 *   sb_secret_quelque_chose_de_long_mais_hors_sujet 00-secret-cookies.spec.ts
 *   sk_test_overlearn_audit_sans_compte_reel        playwright.webhook.config.ts
 *
 * Une barrière qui refuse celles-là sera débranchée en deux jours. Chercher
 * « FAUSSE » dans le texte ne marcherait pas : la liste ci-dessus en compte
 * cinq qui ne le portent pas, et la prochaine valeur d'épreuve ne le portera
 * pas non plus.
 *
 * La règle employée ici ne lit pas le SENS de la chaîne, elle lit sa FORME, et
 * elle tient en une phrase :
 *
 *   UNE VRAIE CLÉ MÉLANGE LETTRES ET CHIFFRES DANS UN MÊME MOT.
 *   UN HUMAIN QUI ÉCRIT UNE FAUSSE VALEUR NE LE FAIT JAMAIS.
 *
 * Techniquement : on découpe le corps de la clé (ce qui suit le préfixe) sur
 * `_` et `-`, et on considère la chaîne comme une VALEUR D'ÉPREUVE si chaque
 * morceau est soit entièrement minuscule, soit entièrement majuscule, soit
 * entièrement chiffré. Un seul morceau qui mélange les casses ou mêle lettres
 * et chiffres suffit à la traiter comme une vraie clé.
 *
 *   FAUSSE_VALEUR_D_EPREUVE   -> FAUSSE | VALEUR | D | EPREUVE   tout majuscule
 *   quelque_chose_de_long…    -> quelque | chose | de | long…    tout minuscule
 *   xxx, test, recette        -> un mot minuscule                 valeur d'épreuve
 *   aB3xK9mQ7pL2vN8wR4tY6u    -> un mot qui mêle casses et chiffres -> CLÉ
 *
 * Pourquoi cette règle tient : les clés de Supabase, Stripe, GitHub et Google
 * sont du base62 tiré au hasard sur au moins 24 caractères. La probabilité
 * qu'un tirage de 24 caractères base62 ne contienne aucun chiffre vaut
 * (52/62)^24, soit environ 3 pour 100 000 ; qu'il n'emploie qu'une seule casse,
 * moins de 10^-15. Autrement dit : une vraie clé qui ressemblerait à une
 * valeur d'épreuve n'arrivera pas, et si elle arrivait, GitHub la verrait de
 * son côté (voir ADR 0080). Le marché est bon dans ce sens-là — il serait
 * mauvais dans l'autre, parce qu'une barrière qui crie au loup est une barrière
 * morte.
 *
 * DEUX GARDE-FOUS s'ajoutent à cette règle, parce qu'elle ne suffirait pas :
 *
 *   1. UN PLANCHER DE LONGUEUR. Le corps doit faire au moins 16 caractères
 *      pour être examiné. En dessous, aucune vraie clé n'existe (la plus
 *      courte des formes surveillées en fait 24) et ce sont des exemples de
 *      documentation. Sans ce plancher, `sb_secret_x9` crierait.
 *
 *   2. AUCUNE EXEMPTION POUR UNE CLÉ PRIVÉE NI POUR UN FICHIER INTERDIT. Un
 *      bloc PEM et un fichier `.p8` ne sont pas des formes qu'on cite en
 *      exemple : ils sont refusés sans discussion, valeur d'épreuve ou pas.
 *
 * ---------------------------------------------------------------------------
 * CE QUE CETTE BARRIÈRE NE VOIT PAS
 * ---------------------------------------------------------------------------
 *
 * Il faut l'écrire ici, parce que la croire plus large qu'elle n'est serait
 * pire que de ne pas l'avoir.
 *
 * 1. ELLE NE VOIT PAS UN SECRET DÉJÀ DANS L'HISTORIQUE. Elle lit l'arbre
 *    courant (ou l'index), pas les 408 commits qui précèdent. L'historique a
 *    été fouillé à la main le 2026-12-09 et il était propre ; c'est un fait
 *    daté, pas une garantie permanente. Une clé commitée hier et retirée
 *    aujourd'hui reste lisible et reste à révoquer.
 *
 * 2. ELLE NE VOIT PAS UN MOT DE PASSE QUI RESSEMBLE À UN MOT ORDINAIRE.
 *    `MOT_DE_PASSE=soleil-42` passe, et il n'existe aucune forme à reconnaître
 *    là. C'est précisément pourquoi `CLAUDE.md` interdit à tout agent d'écrire
 *    un identifiant dans un fichier : cette règle est tenue par la discipline,
 *    pas par ce script.
 *
 * 3. ELLE NE VOIT PAS UNE CLÉ DÉCOUPÉE EN DEUX CHAÎNES. `'sb_secret_' + corps`
 *    ne porte aucune des formes surveillées. Cette barrière en fait elle-même
 *    la démonstration quelques lignes plus bas : elle assemble son propre motif
 *    de clé privée en deux morceaux, pour que son propre fichier source ne
 *    porte pas la forme qu'elle refuse. Ce qui est commode ici serait une
 *    échappatoire ailleurs — et aucune vérification textuelle ne peut la
 *    fermer.
 *
 * 4. ELLE NE VOIT PAS UNE CLÉ CHIFFRÉE, ENCODÉE OU COMPRESSÉE, ni ce qui est
 *    dans un fichier binaire (image, police, archive) : ces fichiers sont
 *    sautés, et les lire n'apprendrait rien d'exploitable.
 *
 * 5. ELLE NE VOIT PAS UNE FORME DE CLÉ QU'ELLE NE CONNAÎT PAS. Un fournisseur
 *    nouveau est un motif à ajouter à `FORMES` ci-dessous. La liste est fermée
 *    par construction : il n'existe pas de détection « générique » qui ne
 *    crierait pas sur une empreinte SHA ou un identifiant de migration.
 *
 * ---------------------------------------------------------------------------
 * CE SCRIPT SE LIT LUI-MÊME, ET IL PASSE.
 * ---------------------------------------------------------------------------
 *
 * Il n'a pas d'exclusion pour son propre fichier, et c'est voulu : une barrière
 * qui s'exempte de son propre contrôle est une barrière dont on ne sait plus ce
 * qu'elle vaut. Les formes citées dans ce commentaire passent parce qu'elles
 * sont des préfixes nus, des valeurs d'épreuve, ou des classes de caractères —
 * pas parce qu'un chemin est écarté.
 */
import { existsSync, readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';

const racine = execFileSync('git', ['rev-parse', '--show-toplevel'], { encoding: 'utf8' }).trim();
const MODE_INDEX = process.argv.includes('--staged');

// ---------------------------------------------------------------------------
// LES FORMES SURVEILLÉES
// ---------------------------------------------------------------------------
//
// Chaque forme capture le CORPS de la clé dans son premier groupe, parce que
// c'est le corps que la règle « vraie clé ou valeur d'épreuve » examine. Le
// corps est capturé LARGEMENT (`_` et `-` compris) même quand le fournisseur
// ne les emploie pas : un préfixe suivi d'un mot français doit être vu en
// entier pour être reconnu comme une valeur d'épreuve. Capturer étroitement
// réduirait `sk_test_overlearn_audit_sans_compte_reel` à « overlearn » — ce qui
// marcherait par chance ici, et raterait le jour où la valeur d'épreuve
// commence par un mot à chiffre.
const CORPS = '[A-Za-z0-9_-]';

const FORMES = [
  {
    nom: 'clé secrète Supabase',
    motif: new RegExp(`\\bsb_secret_(${CORPS}+)`, 'g'),
    geste:
      'la clé `service_role` ne quitte jamais le serveur (CLAUDE.md). ' +
      'La retirer du fichier, la RÉVOQUER dans le tableau de bord Supabase — ' +
      'le dépôt est public, donc elle est à considérer comme connue — et la poser ' +
      'en secret de dépôt ou dans le Trousseau.',
  },
  {
    nom: 'clé publiable Supabase',
    motif: new RegExp(`\\bsb_publishable_(${CORPS}+)`, 'g'),
    geste:
      'même publiable, une clé de projet nomme le projet et sa région : elle vit ' +
      "dans une variable d'environnement (`NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`), " +
      'jamais dans un fichier suivi.',
  },
  {
    nom: 'clé Stripe en production',
    motif: new RegExp(`\\b(?:sk|rk)_live_(${CORPS}+)`, 'g'),
    geste:
      'une clé `live` donne accès aux paiements réels. La RÉVOQUER dans le ' +
      "tableau de bord Stripe, puis la poser en variable d'environnement.",
  },
  {
    nom: 'clé Stripe de test',
    motif: new RegExp(`\\bsk_test_(${CORPS}+)`, 'g'),
    geste:
      "une clé de test ne coûte pas d'argent mais ouvre le compte de test : " +
      "la retirer, la faire tourner, et la poser en variable d'environnement.",
  },
  {
    nom: 'jeton GitHub (classique)',
    motif: new RegExp(`\\bghp_(${CORPS}+)`, 'g'),
    geste:
      'un jeton `ghp_` vaut un accès en écriture au dépôt. Le RÉVOQUER sur ' +
      'github.com/settings/tokens, puis employer `GITHUB_TOKEN` fourni par la CI.',
  },
  {
    nom: 'jeton GitHub (à portée fine)',
    motif: new RegExp(`\\bgithub_pat_(${CORPS}+)`, 'g'),
    geste:
      'un jeton `github_pat_` vaut un accès au dépôt. Le RÉVOQUER sur ' +
      'github.com/settings/tokens, puis employer `GITHUB_TOKEN` fourni par la CI.',
  },
  {
    nom: "clé d'API Google",
    motif: new RegExp(`\\bAIza(${CORPS}+)`, 'g'),
    geste:
      'une clé `AIza` est facturée à son propriétaire. La RÉVOQUER dans la ' +
      "console Google Cloud, puis la poser en variable d'environnement.",
  },
];

// ---------------------------------------------------------------------------
// LES JWT — une forme qu'on ne reconnaît pas, on la DÉCODE
// ---------------------------------------------------------------------------
//
// `eyJ` est simplement `{"` en base64url : c'est le début de tout JSON encodé,
// pas seulement d'un jeton. Chercher la forme `eyJ…` + point + segment
// crierait sur n'importe quelle charge JSON encodée — une empreinte de test,
// un paramètre d'URL, un exemple de documentation.
//
// On ne devine donc pas : on DÉCODE le premier segment et on exige qu'il soit
// un objet JSON portant `alg`. C'est la définition d'un en-tête JOSE. Aucune
// règle de forme n'est aussi sûre, et celle-ci ne peut pas crier à tort : un
// texte qui décode en `{"alg":…}` EST un en-tête de jeton.
//
// La règle « valeur d'épreuve » ne s'applique pas ici : un faux JWT lisible
// (« eyJ… » suivi de mots) ne décode pas en JSON, donc il n'est pas vu du tout.
const MOTIF_JWT = /\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}(?:\.[A-Za-z0-9_-]+)?/g;

function estUnJeton(texte) {
  const entete = texte.split('.')[0];
  try {
    const json = Buffer.from(entete.replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString(
      'utf8',
    );
    const objet = JSON.parse(json);
    return typeof objet === 'object' && objet !== null && typeof objet.alg === 'string';
  } catch {
    return false;
  }
}

// ---------------------------------------------------------------------------
// LES CLÉS PRIVÉES — refusées sans exemption possible
// ---------------------------------------------------------------------------
//
// Le motif est ASSEMBLÉ EN DEUX MORCEAUX, et c'est délibéré : sans cela, ce
// fichier porterait lui-même la forme qu'il refuse, et il faudrait l'exclure
// de son propre contrôle. C'est aussi la démonstration vivante du trou nº 3
// ci-dessus — une clé découpée en deux chaînes n'est pas vue.
const PEM_DEBUT = '-----BEGIN';
const PEM_FIN = 'PRIVATE KEY-----';
const MOTIF_PEM = new RegExp(`${PEM_DEBUT}[A-Z ]*${PEM_FIN}`, 'g');

// ---------------------------------------------------------------------------
// LES FICHIERS QUI N'ONT RIEN À FAIRE DANS LE DÉPÔT
// ---------------------------------------------------------------------------
//
// Ces fichiers sont déjà dans `.gitignore`, mais `.gitignore` ne protège pas :
// `git add -f` passe outre, et un fichier déjà suivi n'est plus jamais ignoré.
// Le contrôle porte donc sur ce qui est RÉELLEMENT suivi ou indexé.
const FICHIERS_INTERDITS = [
  {
    nom: "fichier d'environnement",
    // `.env`, `.env.local`, `.env.production` — mais pas `.env.example`, qui
    // montre la FORME attendue avec des valeurs vides, et qui doit être suivi.
    test: (relatif) => {
      const base = path.basename(relatif);
      return /^\.env(\..+)?$/.test(base) && !base.endsWith('.example');
    },
    geste:
      'un `.env` porte des valeurs réelles. `git rm --cached <fichier>`, puis ' +
      'documenter la variable dans `.env.example` avec une valeur VIDE.',
  },
  {
    nom: 'clé ou certificat',
    test: (relatif) => /\.(p8|p12|pem|key|keystore|jks|mobileprovision)$/i.test(relatif),
    geste:
      'ces fichiers sont des clés. `git rm --cached <fichier>`, importer la clé ' +
      'là où elle sert (Trousseau, secrets de dépôt), puis mettre le fichier à la ' +
      'Corbeille dans la même session (règle de nettoyage de CLAUDE.md).',
  },
];

const MOTIF_COMPTE_DE_SERVICE = /"type"\s*:\s*"service_account"/g;

// ---------------------------------------------------------------------------
// LES EXCEPTIONS — écrites, justifiées, et VÉRIFIÉES VIVANTES
// ---------------------------------------------------------------------------
//
// La liste est vide aujourd'hui, et c'est la bonne nouvelle : la règle de forme
// suffit sur le dépôt réel (0 fausse alerte sur 1 622 fichiers suivis).
//
// Le mécanisme existe quand même, parce que l'alternative au jour où une
// exception sera nécessaire serait de débrancher la barrière entière. Chaque
// entrée porte son `pourquoi`, et une exception qui ne correspond plus à rien
// FAIT ÉCHOUER la barrière : une exclusion morte couvrirait le prochain
// fichier portant ce nom, sans que personne ne l'ait décidé. C'est la même
// règle que `GENERES` dans `check-ios-keys.mjs`, pour la même raison.
/** @type {{fichier: string, extrait: string, pourquoi: string}[]} */
const EXCEPTIONS = [];

// ---------------------------------------------------------------------------
// LES FICHIERS BINAIRES NE SONT PAS LUS
// ---------------------------------------------------------------------------
//
// Deux filtres, et le second est celui qui compte : l'extension se trompe, un
// octet nul ne se trompe pas.
const EXTENSIONS_BINAIRES = new Set([
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.ico',
  '.pdf',
  '.zip',
  '.gz',
  '.tgz',
  '.woff',
  '.woff2',
  '.ttf',
  '.otf',
  '.mp3',
  '.mp4',
  '.mov',
  '.wav',
  '.car',
  '.xcassets',
  '.jar',
  '.aar',
  '.so',
  '.dylib',
  '.a',
  '.o',
  '.class',
  '.heic',
]);

function fichiersAExaminer() {
  if (MODE_INDEX) {
    // L'INDEX, PAS L'ARBRE DE TRAVAIL. Un hook doit contrôler ce qui PART dans
    // le commit. Lire le fichier du disque laisserait passer un `git add` suivi
    // d'une correction locale : le commit porterait la clé, pas le disque.
    const sortie = execFileSync(
      'git',
      ['diff', '--cached', '--name-only', '--diff-filter=ACMR', '-z'],
      { cwd: racine, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 },
    );
    return sortie.split('\0').filter(Boolean);
  }
  const sortie = execFileSync('git', ['ls-files', '-z'], {
    cwd: racine,
    encoding: 'utf8',
    maxBuffer: 64 * 1024 * 1024,
  });
  return sortie.split('\0').filter(Boolean);
}

function contenu(relatif) {
  if (MODE_INDEX) {
    try {
      return execFileSync('git', ['show', `:${relatif}`], {
        cwd: racine,
        maxBuffer: 32 * 1024 * 1024,
      });
    } catch {
      return null;
    }
  }
  const complet = path.join(racine, relatif);
  if (!existsSync(complet)) return null; // suivi mais absent : rien à lire.
  try {
    return readFileSync(complet);
  } catch {
    return null;
  }
}

/**
 * LA RÈGLE, EN CODE. Voir l'explication en tête de fichier.
 *
 * Rend `true` si le corps a la forme d'une valeur écrite par un humain : des
 * mots séparés par `_` ou `-`, chacun d'une seule casse ou entièrement
 * chiffré. Un seul morceau mêlant casses ou lettres et chiffres rend `false`,
 * et la chaîne est alors traitée comme une vraie clé.
 */
function estUneValeurDEpreuve(corps) {
  const morceaux = corps.split(/[_-]+/).filter(Boolean);
  if (morceaux.length === 0) return true;
  return morceaux.every(
    (morceau) => /^[a-z]+$/.test(morceau) || /^[A-Z]+$/.test(morceau) || /^[0-9]+$/.test(morceau),
  );
}

/** Le plancher sous lequel aucune vraie clé n'existe. Voir le garde-fou nº 1. */
const LONGUEUR_MINIMALE_DU_CORPS = 16;

const fautes = [];
const exceptionsVues = new Set();
let fichiersLus = 0;
let fichiersBinaires = 0;
let valeursDEpreuveLaissees = 0;

function ligneDe(texte, index) {
  return texte.slice(0, index).split('\n').length;
}

function signaler(relatif, texte, index, nom, extrait, geste) {
  const exception = EXCEPTIONS.find(
    (entree) => entree.fichier === relatif && extrait.includes(entree.extrait),
  );
  if (exception) {
    exceptionsVues.add(`${exception.fichier}|${exception.extrait}`);
    return;
  }
  fautes.push({
    ou: `${relatif}:${ligneDe(texte, index)}`,
    quoi: nom,
    // L'EXTRAIT EST TRONQUÉ, ET C'EST UNE RÈGLE DE SÉCURITÉ, PAS DE CONFORT.
    // Le journal d'une CI publique est lisible par tout le monde. Afficher la
    // clé entière pour dire qu'il ne faut pas la publier serait absurde : on
    // montre de quoi la retrouver dans le fichier, pas de quoi s'en servir.
    extrait: `${extrait.slice(0, 12)}… (${extrait.length} caractères, masqués)`,
    geste,
  });
}

for (const relatif of fichiersAExaminer()) {
  // 1. LE NOM DU FICHIER D'ABORD. Un `.p8` est refusé sans qu'on l'ouvre.
  for (const interdit of FICHIERS_INTERDITS) {
    if (interdit.test(relatif)) {
      fautes.push({
        ou: relatif,
        quoi: interdit.nom,
        extrait: 'le fichier lui-même, quel que soit son contenu',
        geste: interdit.geste,
      });
    }
  }

  if (EXTENSIONS_BINAIRES.has(path.extname(relatif).toLowerCase())) {
    fichiersBinaires += 1;
    continue;
  }

  const octets = contenu(relatif);
  if (octets === null) continue;
  if (octets.includes(0)) {
    fichiersBinaires += 1;
    continue;
  }

  const texte = octets.toString('utf8');
  fichiersLus += 1;

  // 2. LES CLÉS PRIVÉES. Aucune exemption de forme.
  for (const trouve of texte.matchAll(MOTIF_PEM)) {
    signaler(
      relatif,
      texte,
      trouve.index,
      'clé privée (bloc PEM)',
      trouve[0],
      'une clé privée ne vit jamais dans un dépôt. `git rm --cached <fichier>`, ' +
        "la révoquer ou la faire tourner chez son émetteur, et l'importer dans le " +
        'Trousseau ou dans les secrets de dépôt.',
    );
  }

  // 3. LES JETONS. Décodés, pas devinés.
  for (const trouve of texte.matchAll(MOTIF_JWT)) {
    if (!estUnJeton(trouve[0])) continue;
    signaler(
      relatif,
      texte,
      trouve.index,
      'jeton JOSE/JWT (ancienne forme des clés Supabase)',
      trouve[0],
      'un JWT porte une signature valable : il est à RÉVOQUER, pas seulement à ' +
        'retirer. Dans le tableau de bord Supabase, faire tourner les clés du ' +
        "projet, puis poser la nouvelle en variable d'environnement.",
    );
  }

  // 4. LES CLÉS À PRÉFIXE. C'est ici qu'intervient la règle de forme.
  for (const forme of FORMES) {
    forme.motif.lastIndex = 0;
    for (const trouve of texte.matchAll(forme.motif)) {
      const corps = trouve[1];
      if (corps.length < LONGUEUR_MINIMALE_DU_CORPS) continue;
      if (estUneValeurDEpreuve(corps)) {
        valeursDEpreuveLaissees += 1;
        continue;
      }
      signaler(relatif, texte, trouve.index, forme.nom, trouve[0], forme.geste);
    }
  }

  // 5. LES COMPTES DE SERVICE GOOGLE. Le JSON le dit lui-même.
  if (relatif.endsWith('.json')) {
    for (const trouve of texte.matchAll(MOTIF_COMPTE_DE_SERVICE)) {
      signaler(
        relatif,
        texte,
        trouve.index,
        'JSON de compte de service Google',
        trouve[0],
        'ce fichier porte une clé privée. `git rm --cached <fichier>`, supprimer la ' +
          'clé dans la console Google Cloud, et mettre le fichier à la Corbeille.',
      );
    }
  }
}

// UNE EXCEPTION MORTE FAIT ÉCHOUER LA BARRIÈRE. Voir le commentaire d'EXCEPTIONS.
for (const entree of EXCEPTIONS) {
  if (!entree.fichier || !entree.extrait || !entree.pourquoi) {
    fautes.push({
      ou: 'scripts/check-secrets.mjs',
      quoi: 'exception mal formée',
      extrait: JSON.stringify(entree),
      geste: 'une exception porte un fichier, un extrait et un pourquoi.',
    });
    continue;
  }
  if (!exceptionsVues.has(`${entree.fichier}|${entree.extrait}`)) {
    fautes.push({
      ou: 'scripts/check-secrets.mjs',
      quoi: 'exception morte',
      extrait: `${entree.fichier} / ${entree.extrait}`,
      geste:
        'cette exception ne correspond plus à rien : la retirer. Une exclusion qui ' +
        "survit à ce qu'elle couvrait couvrirait la prochaine chaîne portant ce nom.",
    });
  }
}

const perimetre = MODE_INDEX ? "l'index (ce qui part dans le commit)" : 'les fichiers suivis';

// Les refus sont TRIÉS par fichier puis par ligne. Les passes ne tournent pas
// dans l'ordre du fichier (les clés privées d'abord, les préfixes ensuite) : sans
// tri, la ligne 10 s'affichait avant la ligne 2, et on relit son propre fichier
// en zigzag pour corriger.
fautes.sort((a, b) => {
  const [fa, la = '0'] = a.ou.split(/:(?=\d+$)/);
  const [fb, lb = '0'] = b.ou.split(/:(?=\d+$)/);
  return fa === fb ? Number(la) - Number(lb) : fa.localeCompare(fb);
});

if (fautes.length > 0) {
  console.error(`Barrière « secrets » : ${fautes.length} refus — ${perimetre}.\n`);
  for (const faute of fautes) {
    console.error(`  ✗ ${faute.ou}`);
    console.error(`      ${faute.quoi} : ${faute.extrait}`);
    console.error(`      → ${faute.geste}\n`);
  }
  console.error(
    'LE DÉPÔT EST PUBLIC. Une clé poussée est une clé connue : la retirer du fichier\n' +
      "ne suffit pas, il faut la RÉVOQUER chez son émetteur. Si c'est une valeur\n" +
      "d'épreuve, l'écrire en mots d'une seule casse (sb_secret_FAUSSE_VALEUR_D_EPREUVE,\n" +
      'sb_publishable_xxx) : la barrière les laisse passer par règle, pas par liste.\n' +
      'Voir docs/adr/0080-un-secret-est-refuse-avant-le-commit.md.',
  );
  process.exit(1);
}

console.log(
  `Barrière « secrets » : aucun secret dans ${perimetre}. ` +
    `${fichiersLus} fichier(s) lu(s), ${fichiersBinaires} binaire(s) sauté(s), ` +
    `${valeursDEpreuveLaissees} valeur(s) d'épreuve laissée(s) passer par règle de forme. ` +
    `Elle ne voit ni l'historique, ni un mot de passe en clair, ni une clé découpée ` +
    `en deux chaînes — voir l'en-tête du script.`,
);
