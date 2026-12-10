/**
 * CE QUE CES TESTS GARDENT : qu'un classeur reste un classeur.
 *
 * Le format n'a aucune tolérance utile — un octet de travers et le tableur
 * propose de « réparer le fichier », ce qui est exactement l'avertissement que
 * ce lot existe pour supprimer. Les tests lisent donc l'archive produite
 * (signatures ZIP, répertoire central, somme de contrôle) et le XML des
 * cellules, plutôt que de se contenter d'un appel sans exception.
 *
 * La preuve INDÉPENDANTE, elle, est ailleurs : `scripts/preuve-xlsx.mjs` écrit
 * un classeur, et un lecteur Python (`zipfile` + `ElementTree`, sans aucun
 * rapport avec le code ci-dessous) le relit et dit le type réel des cellules.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { inflateRawSync } from 'node:zlib';
import {
  buildXlsx,
  columnName,
  dateCell,
  dateSerial,
  numberCell,
  sheetName,
  textCell,
  xlsxHeaders,
} from './xlsx';

/** Relit l'archive sans rien supposer : on suit le répertoire central. */
function readZip(bytes: Uint8Array): Map<string, string> {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const parts = new Map<string, string>();

  // Fin du répertoire central : les 22 derniers octets (pas de commentaire).
  const endOffset = bytes.length - 22;
  assert.equal(view.getUint32(endOffset, true), 0x06054b50, 'fin de répertoire central absente');
  const count = view.getUint16(endOffset + 10, true);
  let cursor = view.getUint32(endOffset + 16, true);

  for (let index = 0; index < count; index += 1) {
    assert.equal(view.getUint32(cursor, true), 0x02014b50, 'entrée de répertoire central absente');
    const compressedSize = view.getUint32(cursor + 20, true);
    const nameLength = view.getUint16(cursor + 28, true);
    const localOffset = view.getUint32(cursor + 42, true);
    const name = new TextDecoder().decode(bytes.subarray(cursor + 46, cursor + 46 + nameLength));

    assert.equal(view.getUint32(localOffset, true), 0x04034b50, `en-tête local absent : ${name}`);
    const localNameLength = view.getUint16(localOffset + 26, true);
    const extraLength = view.getUint16(localOffset + 28, true);
    const start = localOffset + 30 + localNameLength + extraLength;
    const data = bytes.subarray(start, start + compressedSize);
    parts.set(name, new TextDecoder().decode(inflateRawSync(data)));

    cursor += 46 + nameLength;
  }

  assert.equal(parts.size, count);
  return parts;
}

test('un classeur porte les sept parties qu un tableur exige', () => {
  const bytes = buildXlsx({ name: 'Textes', rows: [[textCell('a')], [textCell('b')]] });

  // « PK » : la signature d'une archive ZIP. Un CSV renommé ne l'a pas.
  assert.equal(bytes[0], 0x50);
  assert.equal(bytes[1], 0x4b);

  const parts = readZip(bytes);
  for (const path of [
    '[Content_Types].xml',
    '_rels/.rels',
    'xl/workbook.xml',
    'xl/_rels/workbook.xml.rels',
    'xl/styles.xml',
    'xl/sharedStrings.xml',
    'xl/worksheets/sheet1.xml',
  ]) {
    assert.ok(parts.has(path), `partie absente : ${path}`);
  }
});

test('chaque cellule porte son type, et le texte n est jamais un nombre', () => {
  const bytes = buildXlsx({
    name: 'Exercices',
    rows: [
      [textCell('Code'), textCell('Bonne réponse'), textCell('Date')],
      [textCell('0012345678901234'), numberCell(3), dateCell(new Date('2026-12-10T00:00:00Z'))],
    ],
  });
  const sheet = readZip(bytes).get('xl/worksheets/sheet1.xml') ?? '';

  // L'identifiant long : une CHAÎNE (`t="s"`), donc pas de 1,2345E+15.
  assert.match(sheet, /<c r="A2" t="s"><v>\d+<\/v><\/c>/u);
  // Le nombre : pas de `t`, donc un nombre pour le tableur.
  assert.match(sheet, /<c r="B2"><v>3<\/v><\/c>/u);
  // La date : un nombre de jours ET le style de date (`s="2"`).
  assert.match(sheet, /<c r="C2" s="2"><v>46366<\/v><\/c>/u);
  // La ligne d'en-tête : le style gras.
  assert.match(sheet, /<c r="A1" s="1" t="s">/u);
});

test('un texte accentué survit, et les caractères interdits par XML sont retirés', () => {
  const bytes = buildXlsx({
    name: 'Leçons',
    rows: [[textCell('élève & « lavande »')], [textCell('casse\u0007toi')]],
  });
  const parts = readZip(bytes);
  const strings = parts.get('xl/sharedStrings.xml') ?? '';

  assert.match(strings, /élève &amp; « lavande »/u);
  // U+0007 est illégal en XML même échappé : il est retiré, pas échappé.
  assert.match(strings, /cassetoi/u);
  assert.ok(!strings.includes('\u0007'));
  assert.match(parts.get('xl/workbook.xml') ?? '', /name="Leçons"/u);
});

test('une cellule qui commence par un signe egal reste du texte', () => {
  // En CSV il faut la préfixer d'une apostrophe pour qu'Excel ne l'exécute
  // pas ; dans un classeur, une chaîne partagée n'est jamais une formule.
  const bytes = buildXlsx({ name: 'Textes', rows: [[textCell('=1+1')]] });
  const parts = readZip(bytes);
  assert.match(parts.get('xl/sharedStrings.xml') ?? '', /<t xml:space="preserve">=1\+1<\/t>/u);
  assert.doesNotMatch(parts.get('xl/worksheets/sheet1.xml') ?? '', /<f>/u);
});

test('les chaînes répétées ne sont stockées qu une fois', () => {
  const repeated = 'lire-un-pourcentage';
  const bytes = buildXlsx({
    name: 'Leçons',
    rows: [[textCell(repeated)], [textCell(repeated)], [textCell(repeated)]],
  });
  const strings = readZip(bytes).get('xl/sharedStrings.xml') ?? '';
  assert.match(strings, /count="3" uniqueCount="1"/u);
});

test('deux exports du même contenu rendent le même fichier', () => {
  const sheet = { name: 'Textes', rows: [[textCell('a'), numberCell(1)]] };
  assert.deepEqual(buildXlsx(sheet), buildXlsx(sheet));
});

test('le numéro de jour est celui du tableur, et il ne glisse pas d un jour', () => {
  /*
    L'origine est le 30 décembre 1899 à cause du bogue d'origine du format
    (1900 y est bissextile). La conversion est donc juste à partir du
    1er mars 1900, qui est le jour 61 d'un classeur — les deux mois d'avant
    n'existent dans aucun contenu pédagogique, et le format lui-même y est
    faux. On vérifie le repère ET une date du produit.
  */
  assert.equal(dateSerial(new Date('1900-03-01T00:00:00Z')), 61);
  assert.equal(dateSerial(new Date('2026-12-10T00:00:00Z')), 46366);
  // Une heure dans la journée est une fraction de jour, pas un jour de plus.
  assert.equal(dateSerial(new Date('2026-12-10T12:00:00Z')), 46366.5);
});

test('le nom des colonnes dépasse Z sans se tromper', () => {
  assert.equal(columnName(0), 'A');
  assert.equal(columnName(25), 'Z');
  assert.equal(columnName(26), 'AA');
  assert.equal(columnName(51), 'AZ');
  assert.equal(columnName(52), 'BA');
});

test('un nom d onglet est taillé aux limites du tableur', () => {
  assert.equal(sheetName('Exercices'), 'Exercices');
  assert.equal(sheetName('Textes/Leçons'), 'Textes Leçons');
  assert.equal(sheetName('a'.repeat(40)).length, 31);
  assert.equal(sheetName('   '), 'Export');
});

test('la réponse annonce un classeur, et ne se met pas en cache', () => {
  const headers = xlsxHeaders('overlearn-export-text.xlsx');
  assert.equal(
    headers['content-type'],
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
  assert.match(headers['content-disposition'] ?? '', /overlearn-export-text\.xlsx/u);
  assert.equal(headers['cache-control'], 'no-store, private');
});
