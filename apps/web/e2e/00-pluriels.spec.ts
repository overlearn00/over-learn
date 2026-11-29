import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import { createTranslator, formatMessage } from '@over-learn/i18n';

/**
 * PLURIELS — tests unitaires, joués sur un FICHIER DE VECTEURS PARTAGÉ.
 *
 * Aucun navigateur ici : `formatMessage` est pure. Ces tests tournent avec le
 * même outil que les parcours, parce que le projet n'en a qu'un.
 *
 * Les cas ne sont plus écrits ici : ils vivent dans
 * `packages/i18n/test-vectors/icu.json`, lu aussi par la suite Swift
 * d'`OverlearnKit` (ADR 0053). Un pluriel résolu différemment en Swift et en
 * TypeScript donnerait « Tu as réussi 1 questions sur 2 » sur un seul des deux
 * clients ; le seul moyen que cela ne puisse pas arriver est que les deux
 * implémentations répondent du même fichier.
 *
 * Donc : un cas s'ajoute DANS LE FICHIER, jamais ici.
 */

interface IcuVector {
  cas: string;
  gabarit: string;
  variables: Record<string, string | number>;
  locale: string;
  attendu: string;
}

const vectors: IcuVector[] = JSON.parse(
  readFileSync(join(__dirname, '../../../packages/i18n/test-vectors/icu.json'), 'utf8'),
).cas;

test('le fichier de vecteurs est lu et non vide', () => {
  // Un chemin cassé rendrait la boucle vide, donc verte : ce test est la garde.
  expect(vectors.length).toBeGreaterThan(20);
});

for (const vector of vectors) {
  test(`ICU — ${vector.cas}`, () => {
    expect(formatMessage(vector.gabarit, vector.variables, vector.locale)).toBe(vector.attendu);
  });
}

/**
 * Ce qui reste écrit ici : ce qui ne tient pas dans un vecteur, parce qu'il ne
 * s'agit plus du format mais du TRADUCTEUR — l'ordre interpolation puis
 * typographie, et la langue qu'il porte.
 */
test('le traducteur résout le pluriel avec la langue demandée', () => {
  const score = 'Tu as réussi {correct, plural, one {# question} other {# questions}} sur {total}.';
  const badges = '{earned, plural, one {# badge} other {# badges}} earned out of {total}';

  const fr = createTranslator({ strings: { k: score }, locale: 'fr' });
  // Ce texte n'a aucune ponctuation qui appelle une fine insécable : il sort
  // donc tel quel après la typographie.
  expect(fr('k', { correct: 0, total: 1 })).toBe('Tu as réussi 0 question sur 1.');

  const en = createTranslator({ strings: { k: badges }, locale: 'en' });
  expect(en('k', { earned: 0, total: 1 })).toBe('0 badges earned out of 1');
});
