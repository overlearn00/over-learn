#!/usr/bin/env node
/**
 * LA BARRIÈRE QUI EMPÊCHE UNE CLÉ DE REPARTIR SANS ANGLAIS.
 *
 * Au 2026-12-10, six clés sur les 1 099 que posent les migrations n'avaient
 * pas de ligne `en` : `billing.ios.readOnly`, les trois `licences.*` et les
 * deux `staff.onWeb.*`. Ce n'était pas un défaut visible — la règle de repli
 * fait retomber une traduction manquante sur le français, donc un écran
 * anglais s'affiche en français sans rien casser. C'est précisément pour cela
 * que le trou a vécu un mois : rien ne le disait.
 *
 * Ce script le dit. Il relit les migrations et la semence, reconstitue le
 * corpus `ui_strings` tel qu'une base neuve le portera, et ÉCHOUE si une clé
 * n'a pas ses deux langues. Code de sortie non nul, dans `pnpm guards`, donc
 * dans `pnpm verify`, donc dans le travail `quality` de la CI.
 *
 * POURQUOI UNE LECTURE DES FICHIERS ET NON UNE REQUÊTE. La même vérification
 * existe en pgTAP (`supabase/tests/N2_corpus_anglais.sql`) et c'est elle qui
 * fait foi : elle interroge la base réellement montée. Mais le travail
 * `database` de la CI monte Postgres et demande une minute ; celui-ci tourne
 * hors ligne en une seconde, sur une machine sans Docker. Les deux disent la
 * même chose à deux moments différents, et c'est voulu : la barrière rapide
 * attrape l'oubli pendant qu'on écrit la migration, la lente le confirme sur
 * la base.
 *
 * CE QU'IL NE COUVRE PAS, ET POURQUOI C'EST ASSUMÉ. Il ne voit que ce que le
 * dépôt écrit. Une clé créée par Aïda depuis /admin/textes-interface n'est
 * dans aucun fichier : elle n'est donc pas surveillée ici, et la vérifier
 * demanderait de lire la Recette, ce qu'une barrière hors ligne ne fait pas.
 * Le repli français commité en porte dix-sept de ce genre (1 116 clés contre
 * 1 099 dans les migrations) ; leur anglais est l'affaire de l'administration,
 * pas celle de la CI.
 *
 * Usage : node scripts/check-i18n-en.mjs [--json]
 */
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import path from 'node:path';

const racine = path.resolve(import.meta.dirname, '..');
const MIGRATIONS = path.join(racine, 'supabase/migrations');
const SEMENCE = path.join(racine, 'supabase/seed.sql');
const LANGUES_ATTENDUES = ['fr', 'en'];

/**
 * LA SEULE CLÉ QUI A LE DROIT DE N'EXISTER QU'EN FRANÇAIS, ET POURQUOI.
 *
 * `foundations.missingDemo` est posée par la semence SANS ligne `en` — à
 * dessein. Elle sert à MONTRER le repli sur /foundations, la page de preuve de
 * la base locale : en anglais, l'écran doit afficher le français et non la clé
 * brute. Lui ajouter une traduction supprimerait la démonstration que la page
 * existe pour faire.
 *
 * L'exception est NOMMÉE ici, pas obtenue en ignorant la semence : une
 * barrière qui ne regarde qu'une partie du corpus ne dit pas ce qu'elle a
 * l'air de dire. Toute autre clé sans anglais fait échouer ce script, y
 * compris dans la semence.
 */
const SANS_ANGLAIS_VOULU = new Map([
  [
    'foundations.missingDemo',
    'Démonstration du repli fr sur /foundations (semence, base locale) : une ligne en détruirait la preuve.',
  ],
]);

/**
 * Les tuples d'un bloc `values`, en respectant les apostrophes doublées.
 *
 * Le corpus emploie des APOSTROPHES DROITES (`'`), jamais `’` : « Over''Learn »
 * s'écrit avec deux apostrophes droites, et un découpage naïf sur `'` coupe le
 * texte en deux au milieu du nom du produit.
 *
 * La lecture s'arrête au premier `on conflict` / `returning` rencontré hors
 * parenthèse : sans cela, la liste de colonnes de `on conflict (key, lang)`
 * serait lue comme un tuple de plus, et le corpus porterait une clé fantôme
 * nommée « key ».
 */
function tuples(sql) {
  const sortie = [];
  let i = 0;
  let profondeur = 0;
  let courant = '';
  let dansChaine = false;

  while (i < sql.length) {
    const c = sql[i];

    if (dansChaine) {
      if (c === "'") {
        if (sql[i + 1] === "'") {
          courant += "''";
          i += 2;
          continue;
        }
        dansChaine = false;
        courant += c;
        i++;
        continue;
      }
      courant += c;
      i++;
      continue;
    }

    if (c === "'") {
      dansChaine = true;
      courant += c;
      i++;
      continue;
    }

    if (c === '(') {
      profondeur++;
      if (profondeur === 1) {
        courant = '';
        i++;
        continue;
      }
    } else if (c === ')') {
      profondeur--;
      if (profondeur === 0) {
        sortie.push(courant);
        i++;
        continue;
      }
    } else if (profondeur === 0) {
      if (c === ';') break;
      if (/^(on\s+conflict|returning)\b/i.test(sql.slice(i))) break;
    }

    if (profondeur > 0) courant += c;
    i++;
  }

  return sortie;
}

/** Les champs d'un tuple, apostrophes doublées rendues simples. */
function champs(tuple) {
  const sortie = [];
  let courant = '';
  let profondeur = 0;
  let dansChaine = false;

  for (let i = 0; i < tuple.length; i++) {
    const c = tuple[i];

    if (dansChaine) {
      if (c === "'") {
        if (tuple[i + 1] === "'") {
          courant += "'";
          i++;
          continue;
        }
        dansChaine = false;
        continue;
      }
      courant += c;
      continue;
    }

    if (c === "'") {
      dansChaine = true;
      continue;
    }
    if (c === '(') profondeur++;
    if (c === ')') profondeur--;
    if (c === ',' && profondeur === 0) {
      sortie.push(courant.trim());
      courant = '';
      continue;
    }
    courant += c;
  }

  sortie.push(courant.trim());
  return sortie;
}

/** Le SQL privé de ses commentaires de ligne : un exemple en commentaire n'est pas une ligne posée. */
function sansCommentaires(brut) {
  return brut
    .split('\n')
    .map((ligne) => ligne.replace(/^\s*--.*$/, ''))
    .join('\n');
}

const INSERT =
  /insert\s+into\s+public\.ui_strings\s*\(\s*key\s*,\s*lang\s*,\s*value\s*,\s*context\s*\)\s*values/gi;
const SUPPRESSION = /delete\s+from\s+public\.ui_strings([\s\S]*?);/gi;

const corpus = new Map(); // clé → Set(langues)
const origine = new Map(); // clé → fichier qui l'a posée la première fois
const problemes = [];

function pose(cle, langue, fichier) {
  if (!corpus.has(cle)) {
    corpus.set(cle, new Set());
    origine.set(cle, fichier);
  }
  corpus.get(cle).add(langue);
}

function lis(fichier, etiquette) {
  const sql = sansCommentaires(readFileSync(fichier, 'utf8'));

  INSERT.lastIndex = 0;
  let m;
  while ((m = INSERT.exec(sql)) !== null) {
    const reste = sql.slice(m.index + m[0].length);
    for (const tuple of tuples(reste)) {
      const [cle, langue] = champs(tuple);
      if (!cle || !langue) continue;
      pose(cle, langue, etiquette);
    }
  }

  SUPPRESSION.lastIndex = 0;
  let d;
  while ((d = SUPPRESSION.exec(sql)) !== null) {
    const filtre = d[1];
    // La seule suppression du corpus : les questions fréquentes, parties dans
    // leur propre table (`20261111120100_faq_items.sql`). Toute AUTRE forme
    // fait échouer la barrière plutôt que de fausser le compte en silence.
    const motif = filtre.match(/key\s*~\s*'([^']+)'/);
    if (!motif) {
      problemes.push(
        `${etiquette} : suppression de ui_strings non comprise par cette barrière — ` +
          `${filtre.trim().replace(/\s+/g, ' ')}. Mettre le script à jour plutôt que de le contourner.`,
      );
      continue;
    }
    const rx = new RegExp(motif[1]);
    for (const cle of [...corpus.keys()]) {
      if (rx.test(cle)) {
        corpus.delete(cle);
        origine.delete(cle);
      }
    }
  }
}

for (const nom of readdirSync(MIGRATIONS)
  .filter((f) => f.endsWith('.sql'))
  .sort()) {
  lis(path.join(MIGRATIONS, nom), nom);
}
if (existsSync(SEMENCE)) lis(SEMENCE, 'seed.sql');

const manques = [];
const tolerees = [];
for (const [cle, langues] of [...corpus.entries()].sort(([a], [b]) => a.localeCompare(b))) {
  for (const langue of LANGUES_ATTENDUES) {
    if (langues.has(langue)) continue;
    if (langue === 'en' && SANS_ANGLAIS_VOULU.has(cle)) {
      tolerees.push({ cle, raison: SANS_ANGLAIS_VOULU.get(cle) });
      continue;
    }
    manques.push({ cle, langue, fichier: origine.get(cle) });
  }
}

for (const cle of SANS_ANGLAIS_VOULU.keys()) {
  if (!corpus.has(cle)) {
    problemes.push(
      `exception déclarée pour '${cle}', qui n'existe dans aucun fichier : une exception morte ` +
        `couvrirait n'importe quelle clé prenant ce nom plus tard. La retirer.`,
    );
  }
}

if (process.argv.includes('--json')) {
  console.log(
    JSON.stringify(
      {
        cles: corpus.size,
        lignes: [...corpus.values()].reduce((n, l) => n + l.size, 0),
        manques,
        tolerees,
        problemes,
      },
      null,
      2,
    ),
  );
}

const total = corpus.size;
const lignes = [...corpus.values()].reduce((n, l) => n + l.size, 0);

if (problemes.length > 0) {
  console.error('BARRIÈRE i18n : le corpus n’est plus lisible par ce script.\n');
  for (const p of problemes) console.error(`  - ${p}`);
  process.exit(1);
}

if (manques.length > 0) {
  console.error(
    `BARRIÈRE i18n : ${manques.length} ligne(s) de langue manquante sur ${total} clés.\n`,
  );
  for (const { cle, langue, fichier } of manques) {
    console.error(`  - ${cle} : pas de ligne '${langue}' (clé posée par ${fichier})`);
  }
  console.error(
    "\nUne traduction manquante retombe sur le français : l'écran n'est pas cassé, il est" +
      '\ndans la mauvaise langue, et rien ne le dit. Ajouter la ligne dans une NOUVELLE' +
      '\nmigration horodatée — jamais en modifiant un fichier déjà appliqué.',
  );
  process.exit(1);
}

console.log(
  `i18n : ${total} clés ui_strings, ${lignes} lignes, ${LANGUES_ATTENDUES.join(' + ')} au complet` +
    (tolerees.length > 0
      ? ` (${tolerees.length} exception déclarée : ${tolerees.map((t) => t.cle).join(', ')}).`
      : '.'),
);
