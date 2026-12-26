/**
 * CE QUE L'ADMINISTRATION ÉCRIT, et ce qu'elle refuse (lot W1).
 *
 * Chaque test tient à une perte silencieuse : l'écran disait « enregistré » et
 * la base n'avait rien écrit, ou avait écrit autre chose que ce qui était tapé.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { missingSectionParts } from './admin';
import { writeErrorKey } from './errors';
import { EMPTY_FORM_STATE, refused, typedFields } from './form-state';
import { describeBadgeRule } from './pilotage';
import { subjectChoices } from './reference';
import { withStoredOption } from './select-options';
import { mergeLanguages } from './translatable';

test('une écriture qui ne touche aucune ligne est un refus', () => {
  assert.equal(writeErrorKey({ data: [{ id: '1' }], error: null }), null);
  assert.equal(writeErrorKey({ data: [], error: null }), 'error.forbidden');
  assert.equal(writeErrorKey({ data: null, error: null }), 'error.forbidden');
  assert.equal(writeErrorKey({ data: null, error: { code: 'OL037', message: '' } }), 'error.OL037');
});

test('la valeur enregistrée reste dans la liste, et une seule fois', () => {
  const options = [{ value: 'francais', label: 'Français' }];
  assert.equal(withStoredOption(options, 'francais'), options);
  assert.equal(withStoredOption(options, ''), options);
  assert.equal(withStoredOption(options, undefined), options);
  assert.deepEqual(withStoredOption(options, 'anglais'), [
    ...options,
    { value: 'anglais', label: 'anglais' },
  ]);
});

test('une matière fermée n’est proposée qu’au contenu qui la porte', () => {
  const subjects = [
    { value: 'francais', label: 'Français', isActive: true },
    { value: 'anglais', label: 'Anglais', isActive: false },
  ];
  const values = (stored: string) => subjectChoices(subjects, stored).map(({ value }) => value);
  assert.deepEqual(values('anglais'), ['francais', 'anglais']);
  assert.deepEqual(values('francais'), ['francais']);
});

test('les langues qui ne sont pas à l’écran sont gardées', () => {
  assert.deepEqual(mergeLanguages({ fr: 'A', en: 'B', ar: 'C' }, { fr: 'A2', en: '' }), {
    fr: 'A2',
    ar: 'C',
  });
  assert.deepEqual(mergeLanguages(null, { fr: 'A', en: '' }), { fr: 'A' });
});

test('sans français, le champ entier vaut null', () => {
  assert.equal(mergeLanguages({ fr: 'Maths', en: 'Maths' }, { fr: '' }), null);
  assert.equal(mergeLanguages(null, { fr: '' }), null);
});

test('une section à moitié remplie est signalée sur le champ qui manque', () => {
  const sections = [
    { heading: 'Un', body: 'Corps' },
    { heading: 'Deux', body: '  ' },
    { heading: '', body: '' },
    { heading: '', body: 'Quatre' },
  ];
  assert.deepEqual(missingSectionParts(sections), [
    { number: 2, part: 'body' },
    { number: 4, part: 'heading' },
  ]);
});

test('la phrase d’un badge nomme la matière à laquelle il se limite', () => {
  const t = (key: string) => key;
  const label = (code: string) => (code === 'anglais' ? 'Anglais' : code);
  const rule = { type: 'correct_answers', count: 5 };

  assert.equal(describeBadgeRule(rule, t, label), 'badge.rule.correct');
  assert.equal(
    describeBadgeRule({ ...rule, subject_code: 'anglais' }, t, label),
    'badge.rule.correct · Anglais',
  );
  assert.equal(
    describeBadgeRule({ ...rule, without_hints: true, subject_code: 'anglais' }, t, label),
    'badge.rule.correctNoHints · Anglais',
  );
  assert.equal(describeBadgeRule(null, t, label), '');
});

test('la saisie revient entière, case décochée comprise', () => {
  const form = new FormData();
  form.set('label', ' Sport ');
  form.set('$ACTION_ID_1', '');
  const values = typedFields(form, ['is_active']);
  assert.deepEqual(values, { is_active: '', label: ' Sport ' });

  form.set('is_active', '1');
  assert.equal(typedFields(form, ['is_active']).is_active, '1');

  const state = refused(EMPTY_FORM_STATE, 'Non', values, { label: 'Champ' });
  assert.equal(state.revision, 1);
  assert.deepEqual(state.errors, { label: 'Champ' });
});
