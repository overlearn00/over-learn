/**
 * LA BARRIÈRE DE CE LOT : AUCUN EN-TÊTE ÉCRIT EN DUR.
 *
 * Le piège est réel et il est silencieux. `react/jsx-no-literals` ne lit que
 * du JSX, et `scripts/check-no-hardcoded.mjs` ne lit ni le TypeScript ni les
 * phrases : une ligne `const HEADERS = ['Identifiant', …]` dans une route
 * passerait les deux barrières ET une relecture humaine — elle a l'air juste.
 * Le seul contrôle qui l'attrape est celui-ci : on construit la feuille avec un
 * DICTIONNAIRE VIDE et on vérifie qu'il n'en sort aucun français.
 *
 * Comment vérifier que ce test peut échouer (fait avant de l'écrire, et
 * refaisable en trente secondes) : remplacer, dans `columnLabel`, la clé par
 * une phrase — `return 'Identifiant'`. Les deux premiers tests tombent.
 */
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import type { Translator } from '@over-learn/i18n';
import {
  buildCsvRows,
  buildExportSheet,
  columnLabel,
  csvValue,
  splitByChoices,
} from './export-sheet';

const MIGRATIONS = join(import.meta.dirname, '..', '..', '..', 'supabase', 'migrations');

/**
 * Un traducteur d'essai qui NOTE ce qu'on lui demande.
 *
 * Volontairement pas `createTranslator` : celui-ci lirait `fallback.fr.json`,
 * donc du vrai français, et un libellé écrit en dur s'y perdrait. Ici, ce qui
 * n'est pas dans la table rend la chaîne vide — comme en production quand une
 * clé manque.
 */
function recorder(table: Record<string, string> = {}) {
  const asked: string[] = [];
  const translate = (key: string, vars?: Readonly<Record<string, string | number>>): string => {
    asked.push(key);
    const found = table[key];
    if (found === undefined) return '';
    return found.replaceAll('{n}', String(vars?.n ?? ''));
  };
  return { t: translate as unknown as Translator, asked };
}

/** Les colonnes du modèle d'import, par genre. Voir `content_import_columns`. */
const COLUMNS = {
  text: ['slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'],
  exercise: [
    'code',
    'type',
    'subject_code',
    'level_code',
    'text_slug',
    'prompt_fr',
    'choice_1',
    'choice_2',
    'choice_3',
    'choice_4',
    'correct',
    'explanation_fr',
  ],
  lesson: [
    'slug',
    'subject_code',
    'level_code',
    'title_fr',
    'summary_fr',
    'section_heading_fr',
    'section_body_fr',
    'section_kind',
  ],
} as const;

test('aucun en-tête ne vient du code : dictionnaire vide, aucun français', () => {
  for (const [kind, columns] of Object.entries(COLUMNS)) {
    const { t } = recorder();
    const sheet = buildExportSheet({ t, kind, columns, rows: [] });
    const header = sheet.rows[0] ?? [];

    assert.equal(header.length, columns.length);
    header.forEach((cell, index) => {
      assert.equal(cell.kind, 'text');
      /*
        LE DERNIER RECOURS EST LE NOM DE LA COLONNE, jamais une phrase. Si
        quelqu'un écrivait « Identifiant » dans le code, cette égalité tombe —
        c'est tout l'objet de ce test.
      */
      assert.equal(cell.kind === 'text' ? cell.value : '', columns[index]);
    });
  }
});

test('chaque en-tête est demandé à ui_strings, par la clé de sa colonne', () => {
  const { t, asked } = recorder();
  buildExportSheet({ t, kind: 'exercise', columns: COLUMNS.exercise, rows: [] });

  // Les quatre propositions partagent UNE clé à numéro.
  assert.deepEqual(asked, [
    'admin.exercises.title',
    'admin.export.column.code',
    'admin.export.column.type',
    'admin.export.column.subject_code',
    'admin.export.column.level_code',
    'admin.export.column.text_slug',
    'admin.export.column.prompt_fr',
    'admin.export.column.choice',
    'admin.export.column.choice',
    'admin.export.column.choice',
    'admin.export.column.choice',
    'admin.export.column.correct',
    'admin.export.column.explanation_fr',
  ]);
});

test('le texte de ui_strings arrive tel quel dans la cellule, numéro compris', () => {
  const { t } = recorder({
    'admin.texts.title': 'Textes',
    'admin.export.column.slug': 'Identifiant',
    'admin.export.column.choice': 'Proposition {n}',
  });

  assert.equal(columnLabel(t, 'slug'), 'Identifiant');
  assert.equal(columnLabel(t, 'choice_3'), 'Proposition 3');
  assert.equal(buildExportSheet({ t, kind: 'text', columns: ['slug'], rows: [] }).name, 'Textes');
});

test('toute colonne du modèle d import a sa clé posée par une migration', () => {
  /*
    LE CONTRÔLE QUI MANQUERAIT SINON. Une colonne ajoutée au modèle d'import
    sans sa clé donnerait un classeur avec un en-tête technique au milieu des
    phrases françaises — visible seulement par qui ouvre le fichier. Les deux
    côtés sont lus dans le dépôt : les clés dans les migrations, les colonnes
    dans la liste ci-dessus.
  */
  const sql = readdirSync(MIGRATIONS)
    .filter((name) => name.endsWith('.sql'))
    .map((name) => readFileSync(join(MIGRATIONS, name), 'utf8'))
    .join('\n');

  const keys = new Set(
    [...sql.matchAll(/'admin\.export\.column\.([a-z0-9_]+)'/gu)].map((match) => match[1]),
  );

  const columns = new Set(Object.values(COLUMNS).flat());
  for (const column of columns) {
    const expected = /^choice_\d+$/u.test(column) ? 'choice' : column;
    assert.ok(keys.has(expected), `clé absente pour la colonne ${column}`);
  }
});

test('le CSV garde ses en-têtes techniques et sa forme de machine', () => {
  const rows = buildCsvRows(COLUMNS.text, [
    ['les-abeilles', 'francais', 'ce2', 'nature', 'Les abeilles', 'élève'],
  ]);

  // L'en-tête du CSV est la clé que l'import relit, pas une phrase.
  assert.deepEqual(rows[0], [...COLUMNS.text]);
  assert.equal(rows[1]?.[5], 'élève');
});

test('une valeur de CSV reste relisible par la base', () => {
  assert.equal(csvValue(null), '');
  assert.equal(csvValue('0012'), '0012');
  // Pas d'espace de millier : `Intl` embellirait et l'import ne relirait plus.
  assert.equal(csvValue(1234), '1234');
  assert.equal(csvValue(new Date('2026-12-10T08:30:00Z')), '2026-12-10');
});

test('les valeurs typées deviennent des cellules typées', () => {
  const { t } = recorder();
  const sheet = buildExportSheet({
    t,
    kind: 'exercise',
    columns: ['code', 'correct'],
    rows: [
      ['0012345678901234', 2],
      ['', null],
    ],
  });

  assert.deepEqual(sheet.rows[1], [
    { kind: 'text', value: '0012345678901234' },
    { kind: 'number', value: 2 },
  ]);
  // Une absence reste une cellule vide, pas un zéro.
  assert.deepEqual(sheet.rows[2], [
    { kind: 'text', value: '' },
    { kind: 'text', value: '' },
  ]);
});

test('un exercice à plus de quatre propositions est compté, jamais coupé', () => {
  const rows = [2, 4, 5, 6].map((choices) => ({ choices }));
  const { kept, tooLong } = splitByChoices(rows, (row) => row.choices);
  assert.deepEqual(kept, [{ choices: 2 }, { choices: 4 }]);
  assert.equal(tooLong, 2);
});
