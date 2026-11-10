import { expect, test } from '@playwright/test';
import { createTranslator, formatMessage } from '@over-learn/i18n';

/**
 * PLURIELS — tests unitaires.
 *
 * Aucun navigateur ici : `formatMessage` est pure. Ces tests tournent avec le
 * même outil que les parcours, parce que le projet n'en a qu'un.
 *
 * Ce qu'ils protègent : la règle de CHAQUE langue, qui n'est pas la même. En
 * français 0 et 1 sont singuliers (« 0 badge gagné »), en anglais seul 1 l'est
 * (« 0 badges »). C'est exactement ce qu'un `count === 1 ? … : …` écrit dans un
 * écran aurait fait faux une fois sur deux.
 */

const SCORE = 'Tu as réussi {correct, plural, one {# question} other {# questions}} sur {total}.';
const BADGES_EN = '{earned, plural, one {# badge} other {# badges}} earned out of {total}';

test('français : 0 et 1 sont au singulier, 2 au pluriel', () => {
  expect(formatMessage(SCORE, { correct: 0, total: 2 }, 'fr')).toBe(
    'Tu as réussi 0 question sur 2.',
  );
  expect(formatMessage(SCORE, { correct: 1, total: 2 }, 'fr')).toBe(
    'Tu as réussi 1 question sur 2.',
  );
  expect(formatMessage(SCORE, { correct: 2, total: 2 }, 'fr')).toBe(
    'Tu as réussi 2 questions sur 2.',
  );
});

test('anglais : seul 1 est au singulier, 0 est au pluriel', () => {
  expect(formatMessage(BADGES_EN, { earned: 0, total: 6 }, 'en')).toBe('0 badges earned out of 6');
  expect(formatMessage(BADGES_EN, { earned: 1, total: 6 }, 'en')).toBe('1 badge earned out of 6');
  expect(formatMessage(BADGES_EN, { earned: 2, total: 6 }, 'en')).toBe('2 badges earned out of 6');
});

test('une valeur passée en chaîne est lue comme un nombre', () => {
  // Les écrans passent souvent `String(count)` : la règle doit s'appliquer
  // quand même.
  expect(formatMessage(SCORE, { correct: '1', total: '3' }, 'fr')).toBe(
    'Tu as réussi 1 question sur 3.',
  );
});

test('une valeur exacte =N passe devant la catégorie', () => {
  const template = '{count, plural, =0 {Aucun essai} one {# essai} other {# essais}}';
  expect(formatMessage(template, { count: 0 }, 'fr')).toBe('Aucun essai');
  expect(formatMessage(template, { count: 1 }, 'fr')).toBe('1 essai');
  expect(formatMessage(template, { count: 3 }, 'fr')).toBe('3 essais');
});

test('des variables simples vivent à côté et à l’intérieur des branches', () => {
  const template =
    '{count, plural, one {# question · {minutes} min} other {# questions · {minutes} min}}';
  expect(formatMessage(template, { count: 1, minutes: 2 }, 'fr')).toBe('1 question · 2 min');
  expect(formatMessage(template, { count: 4, minutes: 6 }, 'fr')).toBe('4 questions · 6 min');
});

test('une variable absente laisse un trou visible, pas un nombre inventé', () => {
  expect(formatMessage('Bonjour {name}', {}, 'fr')).toBe('Bonjour {name}');
  // Le bloc de pluriel entier reste intact : c'est ce qui permet à une page de
  // passer un GABARIT à un composant client, qui le remplira lui-même.
  expect(formatMessage(SCORE, { total: 2 }, 'fr')).toBe(
    'Tu as réussi {correct, plural, one {# question} other {# questions}} sur 2.',
  );
});

test('le traducteur résout le pluriel avec la langue demandée', () => {
  const fr = createTranslator({ strings: { k: SCORE }, locale: 'fr' });
  // Ce texte n'a aucune ponctuation qui appelle une fine insécable : il sort
  // donc tel quel après la typographie.
  expect(fr('k', { correct: 0, total: 1 })).toBe('Tu as réussi 0 question sur 1.');

  const en = createTranslator({ strings: { k: BADGES_EN }, locale: 'en' });
  expect(en('k', { earned: 0, total: 1 })).toBe('0 badges earned out of 1');
});
