import assert from 'node:assert/strict';
import { test } from 'node:test';
import { legalFingerprint, legalPublishRefusal } from './legal-text';

const saved = { title: 'CGU', body: 'Un\nDeux' };
const opened = legalFingerprint(saved);

test('le texte enregistré se publie, fins de ligne du navigateur comprises', () => {
  assert.equal(legalPublishRefusal(saved, opened, saved), null);
  assert.equal(legalPublishRefusal({ title: 'CGU ', body: 'Un\r\nDeux\r\n' }, opened, saved), null);
});

test('un texte tapé et pas enregistré ne se publie pas', () => {
  const typed = { title: 'CGU', body: 'Un\nTrois' };
  assert.equal(legalPublishRefusal(typed, opened, saved), 'admin.legal.publish.unsaved');
});

test('une version changée ailleurs ne se publie pas', () => {
  const changed = { title: 'CGU', body: 'Autre' };
  assert.equal(legalPublishRefusal(saved, opened, changed), 'admin.legal.publish.changed');
});
