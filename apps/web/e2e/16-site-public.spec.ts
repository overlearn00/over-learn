import { expect, test } from '@playwright/test';
import { authErrorKey } from '../lib/errors';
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

    // L'écran de connexion ne propose plus une porte close.
    await page.goto('/connexion');
    await expect(
      page.getByRole('link', { name: 'Pas encore de compte ? Essayez la démo' }),
    ).toBeVisible();
    await expect(page.getByRole('link', { name: 'En créer un' })).toHaveCount(0);

    // La page d'inscription existe toujours, et explique.
    await page.goto('/inscription');
    await expect(
      page.getByRole('heading', { name: 'Les inscriptions ne sont pas encore ouvertes' }),
    ).toBeVisible();
    await expect(page.getByLabel('Adresse électronique')).toHaveCount(0);

    /*
     * LE CAS D'AÏDA, de bout en bout.
     *
     * Elle a envoyé le formulaire pendant que l'inscription était fermée côté
     * Supabase. GoTrue répond `signup_disabled`, l'action redirige ici avec la
     * clé traduite, et l'écran doit dire ce qui s'est passé ET par où passer —
     * au lieu de « L'opération n'a pas abouti. Réessayez. », qui invitait à
     * refaire ce qui venait d'échouer.
     */
    await page.goto('/inscription?e=auth.error.signUpClosed');
    await expect(
      page.getByText('Les inscriptions ouvrent bientôt. En attendant, essayez la démo.'),
    ).toBeVisible();
    await page.getByRole('link', { name: 'Essayer la démo' }).first().click();
    await expect(page).toHaveURL(/\/demo$/);
  } finally {
    // Les parcours suivants créent des comptes : on rouvre, quoi qu'il arrive.
    await service.from('app_settings').update({ value: true }).eq('key', 'public_signup_open');
  }
});

/**
 * Le code de refus de GoTrue doit avoir sa traduction.
 *
 * Test unitaire : c'est une table de correspondance, elle n'a besoin ni de
 * navigateur ni de base. Et c'est précisément la ligne qui manquait — un code
 * absent de la table retombe sur le message de repli, qui déguise une décision
 * de produit en panne.
 */
test('un refus d’inscription de GoTrue a son message, pas le repli', () => {
  expect(authErrorKey({ code: 'signup_disabled' } as never)).toBe('auth.error.signUpClosed');
  expect(authErrorKey({ code: 'email_provider_disabled' } as never)).toBe(
    'auth.error.signUpClosed',
  );
  // Témoin : un code inconnu doit, lui, retomber sur le repli.
  expect(authErrorKey({ code: 'quelque_chose_dinconnu' } as never)).toBe('auth.error.generic');
});

/**
 * UNE SEULE COULEUR D'ACCENT PAR ÉCRAN.
 *
 * Règle de la charte v2, et la plus facile à perdre de vue : chaque écran
 * ajoute un bouton, chacun paraît important, et au bout de trois corails plus
 * aucun ne dit « c'est par là ». Le test compte, il ne juge pas — c'est
 * justement ce qu'il faut pour une règle qu'on enfreint par accumulation.
 *
 * Les écrans d'authentification étaient tous en indigo jusqu'à cette revue :
 * l'action qui fait avancer n'y était pas distinguée des autres.
 */
const ACCENT_EXPECTED: { path: string; action: string }[] = [
  { path: '/', action: 'Créer un compte' },
  { path: '/connexion', action: 'Se connecter' },
  { path: '/inscription', action: 'Créer le compte' },
  { path: '/mot-de-passe-oublie', action: 'Envoyer le lien' },
  { path: '/demo', action: 'Créer un compte' },
  { path: '/etablissements', action: 'Essayer la démo' },
];

for (const { path, action } of ACCENT_EXPECTED) {
  test(`un seul bouton corail sur ${path}, et c'est « ${action} »`, async ({ page }) => {
    await page.goto(path);
    const accents = page.locator('.ol-button--accent');
    await expect(accents).toHaveCount(1);
    await expect(accents).toHaveText(action);
  });
}

/**
 * L'EN-TÊTE REPLIABLE, SUR TÉLÉPHONE.
 *
 * Ce que le test vérifie n'est pas « ça s'ouvre » mais le contrat
 * d'accessibilité : l'état est annoncé avant qu'on appuie (`aria-expanded`),
 * `Échap` referme, et le focus revient sur le bouton. Sans ce retour, le focus
 * retombe au début du document et l'on recommence tout le parcours.
 *
 * Avant cette revue, la barre faisait trois lignes sur 375 px et les quatre
 * rubriques n'y figuraient pas du tout.
 */
test("sur téléphone, l'en-tête tient sur une ligne et son menu se referme", async ({ page }) => {
  await page.setViewportSize({ width: 375, height: 812 });
  await page.goto('/');

  const header = page.locator('.ol-site-header');
  expect((await header.boundingBox())?.height ?? 0).toBeLessThan(96);

  const toggle = page.getByRole('button', { name: 'Navigation du site' });
  await expect(toggle).toHaveAttribute('aria-expanded', 'false');

  // Fermé, le panneau ne laisse échapper aucune de ses entrées.
  await expect(page.getByRole('link', { name: 'Comment ça marche' })).toHaveCount(0);

  await toggle.click();
  await expect(toggle).toHaveAttribute('aria-expanded', 'true');

  // On vise DANS le panneau : « Établissements » existe aussi dans le pied de
  // page, et le trouver là ne prouverait rien sur le menu.
  const panel = page.locator('.ol-site-nav__panel');
  for (const entry of ['Comment ça marche', 'Parents', 'Établissements', 'Tarifs', 'Connexion']) {
    await expect(panel.getByRole('link', { name: entry })).toBeVisible();
  }

  await page.keyboard.press('Escape');
  await expect(toggle).toHaveAttribute('aria-expanded', 'false');
  await expect(toggle).toBeFocused();
});
