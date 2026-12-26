/**
 * LA BONNE RÉPONSE D'UN EXERCICE, QUAND UN CHAMP EST VIDE.
 *
 * Le défaut réel (2026-12-26) : « A, vide, C, D » avec D cochée enregistrait C
 * comme bonne réponse, et la base l'acceptait — les deux moitiés comptaient les
 * champs vides différemment. Rien ne le disait, sauf l'enfant corrigé à tort.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { correctAfterCompaction, readExerciseBody, writeExerciseBody } from './admin';

const TEXTS = { prompt: 'Consigne', explanation: 'Explication' };
const choices = (content: unknown, lang: 'fr' | 'en') => readExerciseBody(content, lang)?.choices;

/** Ce que la base ferait lire : le libellé que désigne la bonne réponse. */
function answered(labels: string[], correct: string): string | undefined {
  const content = writeExerciseBody(null, 'fr', { ...TEXTS, labels });
  const id = correctAfterCompaction(labels, correct);
  return choices(content, 'fr')?.find((choice) => choice.id === id)?.label;
}

test('la bonne réponse enregistrée est celle qui a été cochée, quel que soit le trou', () => {
  const ids = ['a', 'b', 'c', 'd'];
  for (const full of [
    ['A', 'B', 'C', 'D'],
    ['', 'B', 'C', 'D'],
    ['A', '', 'C', 'D'],
    ['A', 'B', '', 'D'],
    ['A', '', '', 'D'],
    ['A', 'B', '', ''],
  ]) {
    full.forEach((label, slot) => {
      assert.equal(answered(full, ids[slot] ?? ''), label || undefined, `${full} / ${ids[slot]}`);
    });
  }
});

test('sans réponse cochée, rien n’est choisi à la place de la personne', () => {
  assert.equal(correctAfterCompaction(['A', 'B', '', ''], ''), null);
});

const BILINGUAL = {
  fr: {
    ...TEXTS,
    choices: [
      { id: 'a', label: 'Un' },
      { id: 'b', label: 'Deux' },
      { id: 'c', label: 'Trois' },
    ],
  },
  en: {
    prompt: 'Prompt',
    explanation: 'Why',
    choices: [
      { id: 'a', label: 'One' },
      { id: 'b', label: 'Two' },
      { id: 'c', label: 'Three' },
    ],
  },
};

test('une proposition retirée en français emporte sa traduction, et elle seule', () => {
  const content = writeExerciseBody(BILINGUAL, 'fr', { ...TEXTS, labels: ['Un', '', 'Trois', ''] });
  assert.deepEqual(choices(content, 'fr'), [
    { id: 'a', label: 'Un' },
    { id: 'b', label: 'Trois' },
  ]);
  assert.deepEqual(choices(content, 'en'), [
    { id: 'a', label: 'One' },
    { id: 'b', label: 'Three' },
  ]);
});

test('une traduction garde les identifiants du français, et laisse le français intact', () => {
  const labels = ['Uno', 'Dos', 'Tres', 'en trop'];
  const content = writeExerciseBody(BILINGUAL, 'en', { ...TEXTS, labels });
  assert.deepEqual(choices(content, 'fr'), BILINGUAL.fr.choices);
  assert.deepEqual(
    choices(content, 'en')?.map((choice) => choice.id),
    ['a', 'b', 'c'],
  );
});

test('une traduction entièrement vidée est retirée', () => {
  const content = writeExerciseBody(BILINGUAL, 'en', {
    prompt: ' ',
    explanation: '',
    labels: ['', '', '', ''],
  });
  assert.deepEqual(content, { fr: BILINGUAL.fr });
});
