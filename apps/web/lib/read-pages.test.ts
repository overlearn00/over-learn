/**
 * L'EXPORT NE S'ARRÊTE PLUS À MILLE LIGNES (lot W1, n° 11), et un CSV dont les
 * accents sont illisibles n'est plus importé (n° 13).
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildCsv, decodeCsv, parseCsv } from './csv';
import { readPages } from './read-pages';

/** Une table de `size` lignes, servie comme l'API : jamais plus de `cap` à la fois. */
function table(size: number, cap = 1000) {
  const all = Array.from({ length: size }, (_, index) => index);
  return (from: number, to: number) =>
    Promise.resolve({ data: all.slice(from, Math.min(to + 1, from + cap)), error: null });
}

test('toutes les lignes sont lues, une fois chacune, dans l’ordre', async () => {
  for (const size of [0, 1, 499, 500, 501, 1000, 2345]) {
    const rows = await readPages(table(size));
    assert.equal(rows.length, size);
    assert.ok(rows.every((row, index) => row === index));
  }
});

test('une limite de l’API plus basse que nos pages ne perd rien', async () => {
  assert.equal((await readPages(table(1234, 100))).length, 1234);
});

test('une page en erreur arrête tout, au lieu de rendre un début', async () => {
  const read = table(2000);
  const failing = (from: number, to: number) =>
    from < 1000
      ? read(from, to)
      : Promise.resolve({ data: null, error: { code: 'OL033', message: 'Refusé' } });
  await assert.rejects(readPages(failing), { code: 'OL033' });
  await assert.rejects(readPages(() => Promise.resolve({ data: null, error: null })));
});

test('un CSV en UTF-8 se lit, avec ou sans marque en tête', () => {
  const rows = [['titre'], ['Élève, œuvre et 12 €']];
  const withMark = new TextEncoder().encode(buildCsv(rows));
  assert.deepEqual(parseCsv(decodeCsv(withMark) ?? ''), rows);
  assert.equal(decodeCsv(new TextEncoder().encode('élève')), 'élève');
  assert.equal(decodeCsv(new Uint8Array()), '');
});

test('un CSV dans un autre encodage est refusé', () => {
  // « élève » tel qu'Excel l'écrit en CSV ordinaire : Windows-1252, puis Mac.
  assert.equal(decodeCsv(Uint8Array.of(0xe9, 0x6c, 0xe8, 0x76, 0x65)), null);
  assert.equal(decodeCsv(Uint8Array.of(0x8e, 0x6c, 0x8f, 0x76, 0x65)), null);
  // « Texte Unicode » : de l'UTF-16, avec sa marque en tête.
  assert.equal(decodeCsv(Uint8Array.of(0xff, 0xfe, 0x61, 0x00)), null);
});
