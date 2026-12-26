/**
 * LA FEUILLE D'EXPORT : les mêmes données, deux formats.
 *
 * Ce fichier ne lit rien et ne calcule rien. Il reçoit les valeurs telles que
 * la base les a rendues et les met en forme — deux fois, parce que les deux
 * formats n'ont pas le même lecteur :
 *
 *   - le CSV est lu par une MACHINE : c'est lui que `/admin/import` relit, donc
 *     ses en-têtes sont les noms de colonnes du modèle d'import et ses valeurs
 *     restent sous une forme que la base sait reprendre. Il n'a pas changé d'un
 *     octet depuis ce lot ;
 *   - le classeur est lu par AÏDA : ses en-têtes sont des phrases françaises
 *     venues de `ui_strings`, et ses cellules portent leur type.
 *
 * POURQUOI LES DEUX EN-TÊTES DIFFÈRENT, et pourquoi ce n'est pas une
 * incohérence : un en-tête de CSV est une clé technique que l'import reconnaît,
 * un en-tête de classeur est un texte lu par une personne. Confondre les deux
 * obligeait à choisir entre « Aïda lit `section_heading_fr` » et « le réimport
 * ne reconnaît plus rien ». Le raisonnement complet est dans
 * `docs/adr/0082-un-export-lisible-et-un-export-relisible.md`.
 */
import type { Translator } from '@over-learn/i18n';
import { dateCell, numberCell, textCell, type XlsxCell, type XlsxSheet } from './xlsx';

/**
 * Une valeur d'export, telle qu'elle sort de la base.
 *
 * `number` et `Date` ne sont pas des conversions faites ici : ce sont les types
 * que la requête a rendus, conservés jusqu'à la cellule au lieu d'être
 * aplatis en texte dès la première ligne de code. C'est tout ce qu'il faut pour
 * qu'un rang de bonne réponse soit un nombre dans le tableur, et `null` pour
 * qu'une absence reste une absence.
 */
export type ExportValue = string | number | Date | null;

/** Le préfixe des clés d'en-tête. Une clé par colonne du modèle d'import. */
export const COLUMN_LABEL_PREFIX = 'admin.export.column.';

/** `choice_1` … `choice_4` : une seule clé, avec son numéro. */
const CHOICE_COLUMN = /^choice_(\d+)$/u;

/** Les colonnes de propositions du modèle : `choice_1` à `choice_4`. */
export const EXPORTED_CHOICES = 4;

/**
 * SÉPARE LES EXERCICES QUI N'ENTRENT PAS DANS LE TABLEAU.
 *
 * Un exercice peut avoir six propositions, le modèle a quatre colonnes. Coupé à
 * quatre, il aurait l'air entier, et le réimporter avec « mettre à jour »
 * effacerait les autres propositions, même en ligne. Il reste donc hors du
 * fichier, et l'écran dit combien ils sont AVANT de le donner. Les applications
 * font pareil (`Export.lignes` sur Android).
 */
export function splitByChoices<Row>(
  rows: readonly Row[],
  choicesOf: (row: Row) => number,
): { kept: Row[]; tooLong: number } {
  const kept = rows.filter((row) => choicesOf(row) <= EXPORTED_CHOICES);
  return { kept, tooLong: rows.length - kept.length };
}

/** L'onglet porte le nom de la famille de contenu, en français. */
export const SHEET_NAME_KEYS: Record<string, string> = {
  text: 'admin.texts.title',
  exercise: 'admin.exercises.title',
  lesson: 'admin.lessons.title',
};

/**
 * L'EN-TÊTE D'UNE COLONNE, ET LE SEUL ENDROIT OÙ IL SE DÉCIDE.
 *
 * Aucune phrase n'est écrite ici : seulement la clé, construite depuis le nom
 * de la colonne que la base a rendu. Un libellé écrit en dur dans ce fichier
 * ferait échouer `apps/web/lib/export-sheet.test.ts`, qui demande la feuille
 * avec un dictionnaire vide et vérifie qu'il n'en sort AUCUN français.
 *
 * LE DERNIER RECOURS EST LE NOM DE LA COLONNE, pas la clé.
 *
 * Si une colonne était ajoutée au modèle d'import sans que sa clé le soit,
 * `t()` rendrait la chaîne vide — et Aïda ouvrirait un classeur avec une
 * colonne sans titre, ce qui ne se diagnostique pas. On retombe donc sur
 * `section_kind`, qui n'est pas une clé de traduction mais le nom de la colonne,
 * c'est-à-dire EXACTEMENT ce que le CSV affiche déjà en en-tête. Le classeur
 * dégrade vers le CSV, il ne dégrade pas vers le vide.
 */
export function columnLabel(t: Translator, column: string): string {
  const choice = CHOICE_COLUMN.exec(column);
  const label = choice
    ? t(`${COLUMN_LABEL_PREFIX}choice`, { n: Number(choice[1]) })
    : t(`${COLUMN_LABEL_PREFIX}${column}`);
  return label.trim().length > 0 ? label : column;
}

/**
 * LA VALEUR TELLE QUE LE CSV L'ÉCRIT, et pourquoi `Intl` n'entre pas ici.
 *
 * Ce CSV est relu par `validate_content_import`, en base. Un nombre passé par
 * `Intl.NumberFormat('fr')` sortirait « 1 234 » avec une espace fine insécable
 * comme séparateur de milliers : ravissant à l'écran, illisible pour
 * `to_number`. Une date mise au format long français (« 10 décembre 2026 ») ne
 * se reprend pas non plus. Les valeurs d'un format de machine restent donc sous
 * leur forme de machine. C'est dans le CLASSEUR que la question de la langue se
 * pose, et elle y est tranchée autrement : la cellule porte le nombre ou la
 * date, et c'est le tableur — avec la locale de la personne qui l'ouvre — qui
 * la met en forme.
 */
export function csvValue(value: ExportValue): string {
  if (value === null) return '';
  if (typeof value === 'string') return value;
  if (typeof value === 'number') return String(value);
  return value.toISOString().slice(0, 10);
}

/** Les lignes de valeurs en lignes de texte, en-tête technique compris. */
export function buildCsvRows(
  columns: readonly string[],
  rows: readonly ExportValue[][],
): string[][] {
  return [[...columns], ...rows.map((row) => row.map(csvValue))];
}

function cellFor(value: ExportValue): XlsxCell {
  if (value === null) return textCell('');
  if (typeof value === 'number') return numberCell(value);
  if (value instanceof Date) return dateCell(value);
  return textCell(value);
}

/**
 * La feuille à écrire : une ligne d'en-tête traduite, puis les données typées.
 *
 * `kind` ne sert qu'à nommer l'onglet. Un genre inconnu n'arrive pas jusqu'ici
 * — `content_import_columns` rend `null` et la route redirige avant.
 */
export function buildExportSheet(options: {
  t: Translator;
  kind: string;
  columns: readonly string[];
  rows: readonly ExportValue[][];
}): XlsxSheet {
  const { t, kind, columns, rows } = options;
  const nameKey = SHEET_NAME_KEYS[kind];
  const name = nameKey ? t(nameKey) : kind;

  return {
    name: name.trim().length > 0 ? name : kind,
    rows: [
      columns.map((column) => textCell(columnLabel(t, column))),
      ...rows.map((row) => row.map(cellFor)),
    ],
  };
}
