/**
 * UN CLASSEUR .XLSX, ÉCRIT À LA MAIN.
 *
 * Pourquoi ce fichier existe : un CSV ne porte ni son séparateur, ni son
 * encodage, ni le type de ses colonnes. Les trois se devinent à l'ouverture, et
 * Excel en français devine mal les trois. Un `.xlsx` les porte DANS le fichier.
 * Le détail des trois pannes et de ce que chacune coûte : `docs/adr/0082-…`.
 *
 * POURQUOI PAS UNE BIBLIOTHÈQUE. Le besoin ici est d'écrire un classeur à une
 * feuille, sans formule, sans graphique et sans lire quoi que ce soit. Les
 * bibliothèques du marché pèsent de quelques centaines de kilo-octets à
 * plusieurs mégaoctets parce qu'elles savent aussi RELIRE des classeurs vieux
 * de vingt ans — c'est-à-dire analyser des fichiers binaires venus de
 * l'extérieur, dans un produit pour enfants. Ce qui suit tient en un fichier,
 * n'analyse rien, et la même décision a déjà été prise pour `lib/csv.ts`.
 *
 * CE QU'UN .XLSX EST VRAIMENT : une archive ZIP de fichiers XML. D'où les deux
 * moitiés de ce fichier — l'XML du tableur d'abord, le ZIP ensuite.
 *
 * UN GAIN DE SÉCURITÉ, AU PASSAGE. En CSV, une cellule qui commence par `=`
 * est exécutée comme une formule à l'ouverture, et `lib/csv.ts` doit la
 * préfixer d'une apostrophe pour l'empêcher. Dans un classeur, une formule est
 * un élément `<f>` ; une chaîne partagée n'en est pas un, et ne sera jamais
 * évaluée. Le texte sort donc INTACT, apostrophe comprise.
 */
import { deflateRawSync } from 'node:zlib';

/**
 * Une cellule et son type. C'est tout l'intérêt du format : le tableur ne
 * devine plus, il lit.
 *
 *   - `text`   : reste du texte. Un code à douze chiffres ne devient pas
 *                `1,23457E+11`, et un `01` garde son zéro.
 *   - `number` : un nombre, aligné à droite, utilisable dans un calcul.
 *   - `date`   : une vraie date. Affichée au format court DU TABLEUR, donc
 *                `10/12/2026` sur un Mac en français (voir DATE_FORMAT).
 */
export type XlsxCell =
  | { kind: 'text'; value: string }
  | { kind: 'number'; value: number }
  | { kind: 'date'; value: Date };

export interface XlsxSheet {
  /** Le nom de l'onglet. Vu par un humain : il vient donc de `ui_strings`. */
  name: string;
  /** La première ligne est l'en-tête : elle est mise en gras et figée. */
  rows: XlsxCell[][];
}

export function textCell(value: string): XlsxCell {
  return { kind: 'text', value };
}

export function numberCell(value: number): XlsxCell {
  return { kind: 'number', value };
}

export function dateCell(value: Date): XlsxCell {
  return { kind: 'date', value };
}

/* ========================================================================== */
/* XML                                                                         */
/* ========================================================================== */

/**
 * Les caractères qu'XML 1.0 INTERDIT, même échappés.
 *
 * Un texte collé depuis un traitement de texte peut porter un caractère de
 * contrôle (U+0000 à U+0008, U+000B, U+000C, U+000E à U+001F). Écrit tel quel,
 * il produit un classeur qu'Excel refuse d'ouvrir — « le fichier est
 * endommagé » — et la cause est invisible à la relecture. On les retire ; les
 * tabulations et les retours à la ligne, eux, sont légaux et conservés.
 */
// Cette règle d'ESLint interdit les caractères de contrôle dans une
// expression régulière, parce qu'ils y sont presque toujours une faute de
// frappe. Ici ils sont l'objet même du filtre : c'est la seule façon de les
// retirer.
// eslint-disable-next-line no-control-regex
const ILLEGAL_XML = /[\u0000-\u0008\u000B\u000C\u000E-\u001F]/gu;

function escapeXml(value: string): string {
  return value
    .replaceAll(ILLEGAL_XML, '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

/** `0` → `A`, `26` → `AA` : la colonne telle que le tableur la nomme. */
export function columnName(index: number): string {
  let name = '';
  let rest = index;
  while (rest >= 0) {
    name = String.fromCharCode(65 + (rest % 26)) + name;
    rest = Math.floor(rest / 26) - 1;
  }
  return name;
}

/**
 * L'ORIGINE DES DATES D'UN CLASSEUR : le 30 décembre 1899.
 *
 * Une date y est un NOMBRE de jours depuis cette origine. Pourquoi le 30 et
 * non le 31 : le format compte 1900 comme bissextile — elle ne l'est pas —, et
 * décaler l'origine d'un jour est la façon dont tout le monde contourne ce
 * bogue d'origine. Lotus 1-2-3 l'avait, Excel l'a copié pour rester
 * compatible, et le format de fichier l'a figé.
 *
 * Le calcul se fait en UTC. Sur l'heure locale, un export lancé avant une heure
 * de décalage rendrait la veille.
 */
const EPOCH_UTC = Date.UTC(1899, 11, 30);
const DAY_MS = 86_400_000;

export function dateSerial(value: Date): number {
  const utc = Date.UTC(
    value.getUTCFullYear(),
    value.getUTCMonth(),
    value.getUTCDate(),
    value.getUTCHours(),
    value.getUTCMinutes(),
    value.getUTCSeconds(),
  );
  return (utc - EPOCH_UTC) / DAY_MS;
}

/**
 * LE FORMAT D'AFFICHAGE DES DATES : `14`, et c'est un choix.
 *
 * `14` est le format COURT INTÉGRÉ du tableur, et le tableur le rend dans la
 * langue du système : `10/12/2026` sur un Mac en français, `12/10/2026` sur un
 * Mac en anglais. Écrire `dd/mm/yyyy` à la main dans le fichier donnerait une
 * date qui ment une fois sur deux selon qui l'ouvre — exactement ce que la
 * règle « jamais de format écrit à la main » interdit. On confie donc le rendu
 * au tableur, qui est l'`Intl` de l'endroit où le fichier sera lu.
 */
const DATE_FORMAT = 14;

/** Les trois mises en forme du classeur : ordinaire, en-tête, date. */
const STYLE_PLAIN = 0;
const STYLE_HEADER = 1;
const STYLE_DATE = 2;

/**
 * Le nom d'un onglet : 31 caractères au plus, et sans `[ ] : * ? / \`.
 *
 * Ces limites viennent du tableur, pas de nous. Un nom qui les enfreint donne
 * un fichier « à réparer », donc un avertissement à l'ouverture — ce que ce lot
 * existe précisément pour supprimer. Le nom venant de `ui_strings`, une
 * personne pourrait un jour y écrire n'importe quoi : on taille ici plutôt que
 * de l'interdire là-bas.
 */
export function sheetName(name: string): string {
  const cleaned = name.replaceAll(/[[\]:*?/\\]/gu, ' ').trim();
  const cut = cleaned.slice(0, 31).trim();
  return cut.length > 0 ? cut : 'Export';
}

/**
 * LES CHAÎNES SONT PARTAGÉES, pas écrites dans la cellule.
 *
 * `sharedStrings.xml` est la table des textes du classeur ; une cellule porte
 * son NUMÉRO. C'est le chemin qu'empruntent tous les tableurs du marché, donc
 * le mieux éprouvé — Numbers compris. L'autre voie du format (`inlineStr`) est
 * légale mais beaucoup moins parcourue. Et comme les colonnes de tête d'une
 * leçon sont répétées à chaque section, le partage réduit aussi le fichier.
 */
class SharedStrings {
  private readonly index = new Map<string, number>();
  private readonly order: string[] = [];
  /** Nombre d'occurrences, y compris les répétitions : `count` l'attend. */
  private total = 0;

  add(value: string): number {
    this.total += 1;
    const seen = this.index.get(value);
    if (seen !== undefined) return seen;
    const position = this.order.length;
    this.index.set(value, position);
    this.order.push(value);
    return position;
  }

  xml(): string {
    const items = this.order
      // `xml:space="preserve"` : sans lui, un texte qui commence ou finit par
      // une espace la perd à la relecture.
      .map((value) => `<si><t xml:space="preserve">${escapeXml(value)}</t></si>`)
      .join('');
    return (
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"` +
      ` count="${this.total}" uniqueCount="${this.order.length}">${items}</sst>`
    );
  }
}

function cellXml(
  cell: XlsxCell,
  reference: string,
  isHeader: boolean,
  strings: SharedStrings,
): string {
  const style = isHeader ? STYLE_HEADER : cell.kind === 'date' ? STYLE_DATE : STYLE_PLAIN;
  const attributes = `r="${reference}"${style === STYLE_PLAIN ? '' : ` s="${style}"`}`;

  if (cell.kind === 'number') return `<c ${attributes}><v>${cell.value}</v></c>`;
  if (cell.kind === 'date') return `<c ${attributes}><v>${dateSerial(cell.value)}</v></c>`;
  // `t="s"` : la cellule porte le NUMÉRO d'une chaîne partagée, pas le texte.
  return `<c ${attributes} t="s"><v>${strings.add(cell.value)}</v></c>`;
}

/**
 * LA LARGEUR DES COLONNES, mesurée en CARACTÈRES.
 *
 * Pas en pixels : l'unité du format est le caractère de la police par défaut,
 * donc rien à voir avec un `px` d'interface — la règle des tokens ne s'applique
 * pas ici. Sans ces largeurs, une colonne de texte long s'ouvre à huit
 * caractères et Aïda commence sa journée en élargissant onze colonnes à la
 * souris.
 *
 * Bornes : au moins la largeur de l'en-tête, au plus soixante. Un corps de
 * texte fait des milliers de caractères ; une colonne de mille caractères de
 * large rendrait la feuille illisible.
 */
const MIN_WIDTH = 10;
const MAX_WIDTH = 60;

function columnWidths(rows: XlsxCell[][]): number[] {
  const widths: number[] = [];
  for (const row of rows) {
    row.forEach((cell, index) => {
      const length = cell.kind === 'text' ? cell.value.length : cell.kind === 'date' ? 10 : 6;
      widths[index] = Math.max(widths[index] ?? MIN_WIDTH, Math.min(length + 2, MAX_WIDTH));
    });
  }
  return widths;
}

function sheetXml(sheet: XlsxSheet, strings: SharedStrings): string {
  const widths = columnWidths(sheet.rows);
  const cols =
    widths.length === 0
      ? ''
      : `<cols>${widths
          .map(
            (width, index) =>
              `<col min="${index + 1}" max="${index + 1}" width="${width}" customWidth="1"/>`,
          )
          .join('')}</cols>`;

  const body = sheet.rows
    .map((row, rowIndex) => {
      const cells = row
        .map((cell, columnIndex) =>
          cellXml(cell, `${columnName(columnIndex)}${rowIndex + 1}`, rowIndex === 0, strings),
        )
        .join('');
      return `<row r="${rowIndex + 1}">${cells}</row>`;
    })
    .join('');

  const dimension =
    sheet.rows.length === 0
      ? 'A1'
      : `A1:${columnName(Math.max(0, widths.length - 1))}${sheet.rows.length}`;

  return (
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
    `<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">` +
    `<dimension ref="${dimension}"/>` +
    // La ligne d'en-tête reste visible quand on descend dans le fichier, et le
    // filtre pose les menus de tri sur chaque colonne. Deux gestes qu'Aïda
    // ferait à la main sur chaque export.
    `<sheetViews><sheetView workbookViewId="0">` +
    `<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>` +
    `</sheetView></sheetViews>` +
    `<sheetFormatPr defaultRowHeight="15"/>` +
    cols +
    `<sheetData>${body}</sheetData>` +
    (sheet.rows.length > 1 ? `<autoFilter ref="${dimension}"/>` : '') +
    `</worksheet>`
  );
}

/**
 * `styles.xml` : le minimum qu'un tableur accepte SANS proposer de réparer le
 * fichier. Les blocs `fills` (deux entrées obligatoires, dont `gray125`),
 * `borders` et `cellStyleXfs` sont vides de sens ici mais exigés par le format
 * — les omettre produit un avertissement à l'ouverture.
 */
function stylesXml(): string {
  return (
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
    `<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">` +
    `<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>` +
    `<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>` +
    `<fills count="2"><fill><patternFill patternType="none"/></fill>` +
    `<fill><patternFill patternType="gray125"/></fill></fills>` +
    `<borders count="1"><border/></borders>` +
    `<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>` +
    `<cellXfs count="3">` +
    `<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>` +
    `<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>` +
    `<xf numFmtId="${DATE_FORMAT}" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>` +
    `</cellXfs>` +
    // Le style nommé « Normal ». Sans lui, un classeur « ne contient aucun
    // style par défaut » : les lecteurs en inventent un, et ils n'inventent pas
    // le même. C'est le genre de manque qui fait proposer une réparation.
    `<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>` +
    `</styleSheet>`
  );
}

function workbookXml(name: string): string {
  return (
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
    `<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"` +
    ` xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">` +
    `<sheets><sheet name="${escapeXml(sheetName(name))}" sheetId="1" r:id="rId1"/></sheets>` +
    `</workbook>`
  );
}

const CONTENT_TYPES =
  `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
  `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">` +
  `<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>` +
  `<Default Extension="xml" ContentType="application/xml"/>` +
  `<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>` +
  `<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>` +
  `<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>` +
  `<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>` +
  `</Types>`;

const ROOT_RELS =
  `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
  `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
  `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>` +
  `</Relationships>`;

const WORKBOOK_RELS =
  `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
  `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
  `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>` +
  `<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>` +
  `<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>` +
  `</Relationships>`;

/* ========================================================================== */
/* ZIP                                                                         */
/* ========================================================================== */

/**
 * CRC32, écrit ici plutôt que pris dans `node:zlib`.
 *
 * `zlib.crc32` n'existe que depuis Node 22.2 ; le dépôt déclare `node >= 22`,
 * et Vercel choisit la version mineure. Vingt lignes valent mieux qu'un
 * classeur refusé sur un hébergeur dont on ne contrôle pas la mineure — et
 * cette somme de contrôle se vérifie par n'importe quel lecteur de ZIP.
 */
const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let index = 0; index < 256; index += 1) {
    let value = index;
    for (let bit = 0; bit < 8; bit += 1) {
      value = value & 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
    }
    table[index] = value >>> 0;
  }
  return table;
})();

function crc32(data: Uint8Array): number {
  let crc = 0xffffffff;
  for (const byte of data) {
    crc = CRC_TABLE[(crc ^ byte) & 0xff]! ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) >>> 0;
}

interface Entry {
  path: string;
  content: Uint8Array;
}

/**
 * Une archive ZIP, à la main : en-tête local par fichier, puis le répertoire
 * central, puis sa fin. Pas de « descripteur de données » et pas de ZIP64 : la
 * taille est connue avant l'écriture, et un export de contenu pédagogique ne
 * franchit pas les quatre gigaoctets.
 */
function zip(entries: readonly Entry[]): Uint8Array<ArrayBuffer> {
  const parts: Uint8Array[] = [];
  const directory: Uint8Array[] = [];
  let offset = 0;

  for (const entry of entries) {
    const name = new TextEncoder().encode(entry.path);
    const deflated = new Uint8Array(deflateRawSync(entry.content));
    const checksum = crc32(entry.content);

    const local = new DataView(new ArrayBuffer(30));
    local.setUint32(0, 0x04034b50, true); // signature
    local.setUint16(4, 20, true); // version minimale
    local.setUint16(6, 0, true); // drapeaux
    local.setUint16(8, 8, true); // méthode : deflate
    local.setUint16(10, 0, true); // heure
    local.setUint16(12, 0x21, true); // date : 1980-01-01, voir plus bas
    local.setUint32(14, checksum, true);
    local.setUint32(18, deflated.length, true);
    local.setUint32(22, entry.content.length, true);
    local.setUint16(26, name.length, true);
    local.setUint16(28, 0, true); // champ « extra »

    parts.push(new Uint8Array(local.buffer), name, deflated);

    const central = new DataView(new ArrayBuffer(46));
    central.setUint32(0, 0x02014b50, true);
    central.setUint16(4, 20, true); // version d'écriture
    central.setUint16(6, 20, true);
    central.setUint16(8, 0, true);
    central.setUint16(10, 8, true);
    central.setUint16(12, 0, true);
    central.setUint16(14, 0x21, true);
    central.setUint32(16, checksum, true);
    central.setUint32(20, deflated.length, true);
    central.setUint32(24, entry.content.length, true);
    central.setUint16(28, name.length, true);
    central.setUint32(42, offset, true);
    directory.push(new Uint8Array(central.buffer), name);

    offset += 30 + name.length + deflated.length;
  }

  const directoryBytes = directory.reduce((sum, part) => sum + part.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true);
  end.setUint16(8, entries.length, true);
  end.setUint16(10, entries.length, true);
  end.setUint32(12, directoryBytes, true);
  end.setUint32(16, offset, true);

  const all = [...parts, ...directory, new Uint8Array(end.buffer)];
  const total = all.reduce((sum, part) => sum + part.length, 0);
  const result = new Uint8Array(total);
  let cursor = 0;
  for (const part of all) {
    result.set(part, cursor);
    cursor += part.length;
  }
  return result;
}

/* ========================================================================== */

/**
 * LA DATE DES ENTRÉES DE L'ARCHIVE EST FIGÉE au 1er janvier 1980 (`0x21`), et
 * c'est volontaire : deux exports du même contenu rendent alors deux fichiers
 * OCTET POUR OCTET IDENTIQUES. C'est ce qui rend les tests de ce fichier
 * possibles, et c'est aussi la seule date que le ZIP sait écrire sans mentir —
 * l'heure de la machine n'est pas une information du contenu, et `now()` n'a
 * rien à faire dans un export (`CLAUDE.md`, règle 3).
 */
/*
  LE TYPE DU RETOUR EST `Uint8Array<ArrayBuffer>`, et ce n'est pas une
  coquetterie : `Response` n'accepte comme corps qu'un tableau d'octets dont le
  tampon est un vrai `ArrayBuffer`. Avec le `Uint8Array` générique (donc
  « peut-être partagé »), TypeScript refuse l'appel.
*/
export function buildXlsx(sheet: XlsxSheet): Uint8Array<ArrayBuffer> {
  const strings = new SharedStrings();
  // L'ordre compte : la feuille enregistre les chaînes au passage, donc
  // `sharedStrings.xml` ne peut être produit qu'après elle.
  const worksheet = sheetXml(sheet, strings);
  const encoder = new TextEncoder();

  return zip([
    { path: '[Content_Types].xml', content: encoder.encode(CONTENT_TYPES) },
    { path: '_rels/.rels', content: encoder.encode(ROOT_RELS) },
    { path: 'xl/workbook.xml', content: encoder.encode(workbookXml(sheet.name)) },
    { path: 'xl/_rels/workbook.xml.rels', content: encoder.encode(WORKBOOK_RELS) },
    { path: 'xl/styles.xml', content: encoder.encode(stylesXml()) },
    { path: 'xl/sharedStrings.xml', content: encoder.encode(strings.xml()) },
    { path: 'xl/worksheets/sheet1.xml', content: encoder.encode(worksheet) },
  ]);
}

/** Les en-têtes d'une réponse de téléchargement, côté classeur. */
export function xlsxHeaders(filename: string): Record<string, string> {
  return {
    'content-type': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'content-disposition': `attachment; filename="${filename}"`,
    // Même raison que pour le CSV : un export peut porter du contenu non publié.
    'cache-control': 'no-store, private',
  };
}
