import assert from 'node:assert/strict';
import { test } from 'node:test';
import { typedNumber } from './typed-number';

test('un champ vidé est refusé, jamais lu comme zéro', () => {
  for (const emptied of ['', '   ', null]) {
    assert.deepEqual(typedNumber(emptied), { refusal: 'common.required' });
  }
});

test('zéro, un négatif et une virgule se lisent', () => {
  assert.deepEqual(typedNumber('0'), { value: 0 });
  assert.deepEqual(typedNumber(' -7 '), { value: -7 });
  assert.deepEqual(typedNumber('0,5'), { value: 0.5 });
  assert.deepEqual(typedNumber('.5'), { value: 0.5 });
});

test('ce qui n’est pas un nombre est refusé autrement', () => {
  for (const typed of ['sept', '7 jours', '0x10', '1e3', 'Infinity', '1,2,3', '-']) {
    assert.deepEqual(typedNumber(typed), { refusal: 'error.generic' });
  }
});
