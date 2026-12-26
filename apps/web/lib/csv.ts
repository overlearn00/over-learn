/**
 * CSV, lu et écrit à la main.
 *
 * Pourquoi pas une bibliothèque : le besoin tient en soixante lignes, et une
 * dépendance de plus dans un produit pour enfants est une surface de plus à
 * surveiller. Ce qui suit gère ce qu'un tableur produit réellement :
 * guillemets, séparateurs et retours à la ligne DANS une cellule, guillemets
 * doublés, et fins de ligne Windows.
 *
 * Deux détails qui comptent pour Excel, et qui ne se devinent pas :
 *
 *   - la MARQUE D'ORDRE DES OCTETS en tête de fichier. Sans elle, Excel lit un
 *     CSV en Latin-1 et « élève » devient « Ã©lÃ¨ve ». C'est la première chose
 *     qu'on nous reprochera, et elle coûte trois octets.
 *   - le POINT-VIRGULE comme séparateur à l'écriture. Excel en français
 *     n'ouvre correctement que celui-là ; la lecture, elle, accepte les deux.
 *
 * ET UNE TROISIÈME, DE SÉCURITÉ. Une cellule qui commence par `=`, `+`, `-`,
 * `@`, une tabulation ou un retour chariot est exécutée COMME UNE FORMULE par
 * Excel et LibreOffice à l'ouverture du fichier. Un titre d'exercice écrit
 * `=HYPERLINK(...)` par quelqu'un qui a accès à l'import deviendrait donc du
 * code chez Aïda, sur sa machine, hors du navigateur et de toutes ses
 * protections. À l'écriture, ces cellules sont préfixées d'une apostrophe, que
 * le tableur comprend comme « ceci est du texte » ; à la lecture, l'apostrophe
 * est retirée quand elle précède l'un de ces caractères, pour qu'un export
 * réimporté rende exactement ce qui en était sorti.
 */

const BOM = '﻿';

/**
 * Les octets d'un fichier en texte, ou `null` s'il n'est pas en UTF-8.
 *
 * `File.text()` ne refuse jamais : un accent écrit par Excel dans son CSV
 * ordinaire (Windows-1252, ou Mac) devient « � », et l'import l'enregistrait
 * ainsi. Une lecture STRICTE s'arrête au premier octet impossible. On ne devine
 * pas l'encodage d'origine : se tromper abîmerait les accents autrement.
 */
export function decodeCsv(bytes: ArrayBuffer | Uint8Array): string | null {
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  } catch {
    return null;
  }
}

/** Le séparateur d'un fichier : celui qui apparaît le plus dans sa première ligne. */
function detectSeparator(firstLine: string): string {
  const semicolons = (firstLine.match(/;/gu) ?? []).length;
  const commas = (firstLine.match(/,/gu) ?? []).length;
  const tabs = (firstLine.match(/\t/gu) ?? []).length;

  if (tabs > semicolons && tabs > commas) return '\t';
  return commas > semicolons ? ',' : ';';
}

/**
 * Découpe un CSV en lignes de cellules.
 *
 * Un automate à deux états — dans une cellule entre guillemets, ou non — parce
 * qu'un découpage par `split` casse dès qu'une cellule contient le séparateur,
 * ce qui arrive à la première phrase comportant une virgule.
 */
export function parseCsv(input: string): string[][] {
  const text = input.startsWith(BOM) ? input.slice(1) : input;
  if (text.trim().length === 0) return [];

  const separator = detectSeparator(text.split(/\r?\n/u)[0] ?? '');

  const rows: string[][] = [];
  let row: string[] = [];
  let cell = '';
  let quoted = false;

  for (let index = 0; index < text.length; index += 1) {
    const char = text[index];

    if (quoted) {
      if (char === '"') {
        // Deux guillemets de suite : un guillemet littéral.
        if (text[index + 1] === '"') {
          cell += '"';
          index += 1;
        } else {
          quoted = false;
        }
      } else {
        cell += char;
      }
      continue;
    }

    if (char === '"') {
      quoted = true;
    } else if (char === separator) {
      row.push(denormalizeFormula(cell));
      cell = '';
    } else if (char === '\n') {
      row.push(denormalizeFormula(cell));
      rows.push(row);
      row = [];
      cell = '';
    } else if (char !== '\r') {
      cell += char;
    }
  }

  // La dernière ligne n'est pas forcément terminée par un retour.
  if (cell.length > 0 || row.length > 0) {
    row.push(denormalizeFormula(cell));
    rows.push(row);
  }

  // Les lignes entièrement vides viennent d'un retour final ou d'une ligne
  // laissée blanche dans le tableur : elles ne sont pas des données.
  return rows.filter((line) => line.some((value) => value.trim().length > 0));
}

/**
 * Lignes de cellules en objets, d'après la première ligne du fichier.
 *
 * Les en-têtes sont normalisés (minuscules, espaces en tirets bas) pour qu'un
 * fichier où quelqu'un a écrit « Title FR » soit accepté comme `title_fr`.
 */
export function csvToObjects(rows: string[][]): Record<string, string>[] {
  const [header, ...body] = rows;
  if (!header) return [];

  const keys = header.map((name) =>
    name
      .trim()
      .toLowerCase()
      .replaceAll(/[\s-]+/gu, '_'),
  );

  return body.map((line) => {
    const object: Record<string, string> = {};
    keys.forEach((key, index) => {
      if (key.length > 0) object[key] = line[index] ?? '';
    });
    return object;
  });
}

/**
 * Les premiers caractères qu'un tableur lit comme le début d'une formule.
 *
 * `-` en fait partie, et c'est le piège : « -5 » est un nombre pour un humain
 * et une soustraction pour Excel. On préfixe quand même, parce que la colonne
 * n'a aucun moyen de distinguer « -5 » de « -5+cmd|'/c calc'!A1 ».
 */
const FORMULA_STARTS = new Set(['=', '+', '-', '@', '\t', '\r']);

function isFormulaStart(value: string): boolean {
  const first = value.charAt(0);
  return first.length > 0 && FORMULA_STARTS.has(first);
}

/** À l'écriture : une apostrophe devant, et le tableur n'exécute plus rien. */
function neutralizeFormula(value: string): string {
  return isFormulaStart(value) ? `'${value}` : value;
}

/**
 * À la lecture : on retire l'apostrophe que NOUS avons posée.
 *
 * Seulement quand elle précède un caractère de formule — sinon un texte qui
 * commence vraiment par une apostrophe («'tis») perdrait son premier
 * caractère. Un texte qui commencerait par `'-` perdrait bien son apostrophe,
 * et c'est le prix assumé de la symétrie entre export et import.
 */
function denormalizeFormula(value: string): string {
  if (value.startsWith("'") && isFormulaStart(value.slice(1))) return value.slice(1);
  return value;
}

/** Une cellule : entre guillemets dès qu'elle contient un caractère de structure. */
function escapeCell(value: string, separator: string): string {
  if (
    value.includes('"') ||
    value.includes('\n') ||
    value.includes('\r') ||
    value.includes(separator)
  ) {
    return `"${value.replaceAll('"', '""')}"`;
  }
  return value;
}

/** Un fichier CSV prêt pour Excel : marque d'ordre des octets, point-virgule, CRLF. */
export function buildCsv(rows: string[][]): string {
  const separator = ';';
  const body = rows
    .map((line) =>
      line.map((cell) => escapeCell(neutralizeFormula(cell), separator)).join(separator),
    )
    .join('\r\n');

  return `${BOM}${body}\r\n`;
}

/** Les en-têtes d'une réponse de téléchargement. */
export function csvHeaders(filename: string): Record<string, string> {
  return {
    'content-type': 'text/csv; charset=utf-8',
    'content-disposition': `attachment; filename="${filename}"`,
    // Un fichier d'export ne doit pas rester dans un cache intermédiaire : il
    // peut contenir du contenu non publié.
    'cache-control': 'no-store, private',
  };
}
