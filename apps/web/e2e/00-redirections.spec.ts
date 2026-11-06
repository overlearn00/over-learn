import { expect, test } from '@playwright/test';
import { resolveInternalPath } from '../lib/safe-next';

/**
 * Destinations de redirection. Tests unitaires : la fonction est pure, elle
 * n'a besoin ni de navigateur ni de base.
 *
 * Le cas qui a motivé cette fonction est `/\\evil.com` : il commence par une
 * barre oblique et ne commence pas par deux, donc l'ancien contrôle le
 * laissait passer. Le navigateur, lui, traite la barre inversée comme une
 * barre oblique et part sur `//evil.com`, c'est-à-dire chez quelqu'un d'autre.
 */

const ORIGIN = 'https://over-learn.example';
const FALLBACK = '/apres-connexion';

const REFUSED: { value: unknown; why: string }[] = [
  { value: '/\\evil.com', why: 'barre inversée lue comme une barre oblique' },
  { value: '//evil.com', why: 'double barre : autre site' },
  { value: '/%5Cevil.com', why: 'barre inversée encodée' },
  { value: '/%5cevil.com', why: 'barre inversée encodée, minuscule' },
  { value: 'https://evil.com', why: 'URL absolue étrangère' },
  { value: 'http://evil.com/x', why: 'URL absolue étrangère, en clair' },
  { value: '\\\\evil.com', why: 'chemin UNC' },
  { value: '/evil\u0000.com', why: 'caractère de contrôle' },
  { value: '/deux mots', why: 'espace : masque souvent une cible' },
  { value: '/%ZZ', why: 'encodage invalide' },
  { value: 'javascript:alert(1)', why: 'pseudo-protocole' },
  { value: 'apres-connexion', why: 'chemin relatif, pas absolu' },
  { value: '', why: 'vide' },
  { value: null, why: 'absent' },
  { value: 42, why: 'pas une chaîne' },
];

for (const { value, why } of REFUSED) {
  test(`refusé : ${JSON.stringify(value)} — ${why}`, () => {
    expect(resolveInternalPath(value, ORIGIN, FALLBACK)).toBe(FALLBACK);
  });
}

const ACCEPTED: { value: string; expected: string }[] = [
  { value: '/espace-parent', expected: '/espace-parent' },
  { value: '/espace-parent/enfants', expected: '/espace-parent/enfants' },
  { value: '/espace-parent?ok=children.saved', expected: '/espace-parent?ok=children.saved' },
  // Le fragment ne sert à rien côté serveur : il n'est même pas envoyé.
  { value: '/espace-parent#contenu', expected: '/espace-parent' },
  // Un chemin qui remonte reste chez nous : la résolution le normalise.
  { value: '/espace-parent/../qui-joue', expected: '/qui-joue' },
  { value: '/mentions/cgu', expected: '/mentions/cgu' },
];

for (const { value, expected } of ACCEPTED) {
  test(`accepté : ${value}`, () => {
    expect(resolveInternalPath(value, ORIGIN, FALLBACK)).toBe(expected);
  });
}

test('une origine invalide ne fait pas tomber la fonction', () => {
  expect(resolveInternalPath('/espace-parent', 'pas-une-url', FALLBACK)).toBe(FALLBACK);
});
