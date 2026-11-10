import { expect, test } from '@playwright/test';
import { applyTypography, frenchTypography, NARROW_NBSP } from '@over-learn/i18n';

/**
 * TYPOGRAPHIE FRANÇAISE — tests unitaires.
 *
 * Aucun navigateur ici : la fonction est pure, et c'est tout l'intérêt de
 * l'avoir sortie des écrans. Ces tests tournent avec le même outil que les
 * parcours (le projet n'en a qu'un) mais ne touchent ni au réseau, ni à la
 * base, ni au DOM.
 *
 * Ce qu'ils protègent : la règle elle-même, et surtout ses EXCEPTIONS. Une
 * fine insécable posée dans une URL la casse, et une fine dans « 12:30 » est
 * une faute. Ces deux cas sont les seuls endroits où une règle de typographie
 * peut abîmer autre chose qu'elle-même.
 */

/** Pour lire les échecs : l'espace fine est invisible. */
const show = (text: string): string =>
  text.replaceAll(NARROW_NBSP, '[fine]').replaceAll(' ', '[insec]');

function expectTypography(input: string, expected: string): void {
  expect(show(frenchTypography(input))).toBe(show(expected));
}

test('une fine insécable est posée avant la ponctuation haute', () => {
  expectTypography('Besoin d’aide ?', `Besoin d’aide${NARROW_NBSP}?`);
  expectTypography('Attention !', `Attention${NARROW_NBSP}!`);
  expectTypography('Série : 3 jours', `Série${NARROW_NBSP}: 3 jours`);
  expectTypography('Un point ; deux', `Un point${NARROW_NBSP}; deux`);
});

test('les guillemets français ne peuvent plus commencer une ligne', () => {
  expectTypography(
    'le badge « Premier pas »',
    `le badge «${NARROW_NBSP}Premier pas${NARROW_NBSP}»`,
  );
});

test('le pourcentage ne prend une fine que derrière un nombre', () => {
  expectTypography('15 % de 240', `15${NARROW_NBSP}% de 240`);
  // Gabarit de chaîne : rien à espacer, et surtout rien à casser.
  expectTypography('%s', '%s');
});

test("l'espace ordinaire déjà présente est REMPLACÉE, pas doublée", () => {
  expectTypography('Quoi ?!', `Quoi${NARROW_NBSP}?!`);
  // Idempotence : appliquer deux fois ne change plus rien. La fonction tourne
  // sur chaque rendu, et un texte relu ne doit pas s'écarter à chaque passage.
  const once = frenchTypography('Série : 3 jours');
  expect(frenchTypography(once)).toBe(once);
});

test('une adresse web ou électronique reste intacte', () => {
  expectTypography(
    'Voir : https://over-learn.fr/aide?x=1 et contact@over-learn.fr',
    `Voir${NARROW_NBSP}: https://over-learn.fr/aide?x=1 et contact@over-learn.fr`,
  );
});

test('une heure garde ses deux points collés', () => {
  expectTypography('Rendez-vous à 12:30', 'Rendez-vous à 12:30');
});

test('la règle ne vaut que pour le français', () => {
  expect(applyTypography('Need help ?', 'en')).toBe('Need help ?');
  expect(applyTypography('Besoin d’aide ?', 'fr')).toBe(`Besoin d’aide${NARROW_NBSP}?`);
});
