import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import { applyTypography, frenchTypography, NARROW_NBSP } from '@over-learn/i18n';

/**
 * TYPOGRAPHIE FRANÇAISE — tests unitaires, joués sur un FICHIER DE VECTEURS
 * PARTAGÉ.
 *
 * Aucun navigateur ici : la fonction est pure, et c'est tout l'intérêt de
 * l'avoir sortie des écrans.
 *
 * Les cas vivent dans `packages/i18n/test-vectors/typographie.json`, lu aussi
 * par la suite Swift d'`OverlearnKit` (ADR 0053). Ce qu'ils protègent : la
 * règle elle-même, et surtout ses EXCEPTIONS. Une fine insécable posée dans une
 * URL la casse, et une fine dans « 12:30 » est une faute. Ces deux cas sont les
 * seuls endroits où une règle de typographie peut abîmer autre chose qu'elle-même.
 */

interface TypographyVector {
  cas: string;
  entree: string;
  locale: string;
  attendu: string;
}

const vectors: TypographyVector[] = JSON.parse(
  readFileSync(join(__dirname, '../../../packages/i18n/test-vectors/typographie.json'), 'utf8'),
).cas;

/** Pour lire les échecs : l'espace fine est invisible. */
const show = (text: string): string =>
  text.replaceAll(NARROW_NBSP, '[fine]').replaceAll(' ', '[insec]');

test('le fichier de vecteurs est lu et non vide', () => {
  expect(vectors.length).toBeGreaterThan(10);
});

for (const vector of vectors) {
  test(`typographie — ${vector.cas}`, () => {
    expect(show(applyTypography(vector.entree, vector.locale))).toBe(show(vector.attendu));
  });
}

/**
 * Ce qui reste écrit ici : l'idempotence sur TOUS les vecteurs français à la
 * fois. Un vecteur dit « ce texte-là ne bouge plus » ; cette boucle dit « aucun
 * de nos textes ne bouge au second passage », ce qui est la vraie propriété —
 * la fonction tourne à chaque rendu.
 */
test('la fonction est idempotente sur tous les vecteurs français', () => {
  for (const vector of vectors.filter((v) => v.locale === 'fr')) {
    const once = frenchTypography(vector.entree);
    expect(show(frenchTypography(once))).toBe(show(once));
  }
});
