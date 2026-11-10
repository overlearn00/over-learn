import { expect, test } from '@playwright/test';
import { adminClient } from './helpers';

/**
 * LE SITE PUBLIC : accueil, établissements, démonstration.
 *
 * Ce que ces parcours vérifient, au-delà du fait que les pages s'ouvrent :
 *
 *   - la démonstration marche SANS COMPTE. C'est la porte d'entrée du produit
 *     tant que l'inscription est fermée ; si elle demandait une session, il n'y
 *     aurait plus de porte du tout ;
 *   - la question jouable donne son explication dans les DEUX cas, juste ou
 *     faux. C'est la promesse du produit, et elle est tenue côté navigateur,
 *     sans rien écrire ;
 *   - le réglage `public_signup_open` change ce que le site raconte. Il ne
 *     ferme rien à lui seul — la vraie fermeture est côté Supabase — mais il
 *     doit au moins faire ce qu'il annonce.
 */

/** La bonne reformulation, celle qui dit la même chose que la consigne. */
// Apostrophe DROITE : c'est celle du corpus `ui_strings` (256 droites contre
// deux typographiques). Une apostrophe typographique ici ne trouverait rien.
const CORRECT = /Citez deux idées défendues/;
const WRONG = /Résumez en deux phrases/;

test("l'accueil présente le produit et la question s'essaie", async ({ page }) => {
  await page.goto('/');

  await expect(page.getByRole('heading', { level: 1 })).toContainText("S'entraîner en français");
  await expect(page.getByRole('heading', { name: 'Comment ça marche' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Essayez une question' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Tarifs' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Questions fréquentes' })).toBeVisible();

  // L'accueil de l'élève est MONTRÉ, pas décrit : le cadre porte le vrai
  // balisage de l'écran, avatar compris.
  await expect(page.getByText("L'écran d'accueil d'un élève")).toBeVisible();

  // Mauvaise réponse : l'explication arrive quand même.
  await page.getByRole('radio', { name: WRONG }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Pas tout à fait')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Et on peut recommencer, sans rechargement et sans rien avoir enregistré.
  await page.getByRole('button', { name: 'Réessayer' }).click();
  await page.getByRole('radio', { name: CORRECT }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Bien vu !')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
});

test('la page établissements existe et reprend les cinq publics', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('link', { name: 'Voir la page établissements' }).click();

  await expect(page).toHaveURL(/\/etablissements$/);
  await expect(page.getByRole('heading', { level: 1 })).toContainText('établissements');

  for (const audience of [
    'Écoles, collèges, lycées',
    'Conseils régionaux',
    'Missions locales',
    'Universités',
    'Associations et foyers',
  ]) {
    await expect(page.getByRole('heading', { name: audience })).toBeVisible();
  }

  await expect(page.getByRole('heading', { name: 'Travailler ensemble' })).toBeVisible();
});

test('la démonstration s’ouvre sans compte et n’enregistre rien', async ({ page }) => {
  // Aucune connexion avant : c'est tout l'objet du test.
  await page.goto('/demo');

  await expect(page.getByRole('heading', { level: 1, name: 'La démonstration' })).toBeVisible();
  await expect(page.getByText('Démo', { exact: true })).toBeVisible();
  await expect(
    page.getByText("Rien de ce que vous faites ici n'est enregistré.").first(),
  ).toBeVisible();

  // Les trois moments annoncés.
  await expect(page.getByRole('heading', { name: "L'accueil de l'élève" })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Un exercice', exact: true })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Une lecture', exact: true })).toBeVisible();

  // L'exercice se joue, et donne son explication.
  await page.getByRole('radio', { name: CORRECT }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Toujours aucune session : la démonstration n'a pas ouvert de compte.
  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/connexion/);
});

test('inscription fermée : le site le dit, et propose la démonstration', async ({ page }) => {
  const service = adminClient();

  await service.from('app_settings').update({ value: false }).eq('key', 'public_signup_open');

  try {
    await page.goto('/');
    // L'appel à l'action de la barre bascule sur la démonstration.
    await expect(page.getByRole('link', { name: 'Essayer la démo' }).first()).toBeVisible();
    await expect(page.getByRole('link', { name: 'Créer un compte' })).toHaveCount(0);

    // La page d'inscription existe toujours, et explique.
    await page.goto('/inscription');
    await expect(
      page.getByRole('heading', { name: 'Les inscriptions ne sont pas encore ouvertes' }),
    ).toBeVisible();
    await expect(page.getByLabel('Adresse électronique')).toHaveCount(0);
  } finally {
    // Les parcours suivants créent des comptes : on rouvre, quoi qu'il arrive.
    await service.from('app_settings').update({ value: true }).eq('key', 'public_signup_open');
  }
});
