import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  DEMO_ADMIN,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
  unlockWithPin,
} from '../e2e/helpers';

/**
 * CAPTURES DE LA DESIGN V2 — phase G.
 *
 * Tous les écrans du produit, aux QUATRE points de rupture du plan : 375
 * (téléphone), 768 (tablette), 1280 et 1440 (ordinateur). C'est la pièce que
 * l'audit regarde sans monter la base, et c'est aussi la seule façon de voir
 * qu'un écran tient à 768 — la taille que personne n'ouvre en travaillant.
 *
 * Ce n'est pas un test : rien n'est vérifié ici. Ce qui VÉRIFIE, c'est
 * `e2e/17-largeur-320.spec.ts`, qui refuse qu'une page déborde à 320 px, et il
 * tourne dans la CI.
 *
 * Les captures de `design-v1` ont été supprimées à la phase G (sauf les quatre
 * comparaisons maquette/écran, qui prouvent autre chose) : deux jeux de
 * captures qui se ressemblent sont un piège, on finit par lire le mauvais.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'design-v2');
const PIN = '4815';
const CHILD = 'Lina';
const LEVEL = '4e';

/** Les écrans d'administration qui s'ouvrent par une simple adresse. */
const ADMIN_SCREENS: readonly { path: string; name: string }[] = [
  { path: '/admin', name: 'admin-tableau-de-bord' },
  { path: '/admin/exercices', name: 'admin-exercices' },
  { path: '/admin/exercices/nouveau', name: 'admin-exercice-nouveau' },
  { path: '/admin/textes', name: 'admin-textes' },
  { path: '/admin/lecons', name: 'admin-lecons' },
  { path: '/admin/medias', name: 'admin-images' },
  { path: '/admin/import', name: 'admin-import' },
  { path: '/admin/site', name: 'admin-contenu-du-site' },
  { path: '/admin/faq', name: 'admin-questions-frequentes' },
  { path: '/admin/matieres', name: 'admin-matieres' },
  { path: '/admin/themes', name: 'admin-themes' },
  { path: '/admin/textes-interface', name: 'admin-textes-interface' },
  { path: '/admin/badges', name: 'admin-badges' },
  { path: '/admin/avatar', name: 'admin-avatar' },
  { path: '/admin/familles', name: 'admin-familles' },
  { path: '/admin/journal', name: 'admin-journal' },
  { path: '/admin/simulation', name: 'admin-simulation' },
  { path: '/admin/reglages', name: 'admin-reglages' },
  { path: '/admin/formules', name: 'admin-formules' },
  { path: '/admin/mentions', name: 'admin-mentions-legales' },
  { path: '/admin/equipe', name: 'admin-equipe' },
  { path: '/admin/securite', name: 'admin-securite' },
];

test('captures de la design v2', async ({ page, browser }, testInfo) => {
  const width = testInfo.project.use.viewport?.width ?? 0;
  mkdirSync(DIRECTORY, { recursive: true });

  let index = 0;
  const shootOn = async (target: Page, name: string): Promise<void> => {
    index += 1;
    await target.screenshot({
      path: join(DIRECTORY, `${String(index).padStart(2, '0')}-${name}-${width}.png`),
      fullPage: true,
    });
  };
  const shoot = async (name: string): Promise<void> => shootOn(page, name);

  // =============================================================== public
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('accueil-public');

  await page.goto('/etablissements');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('etablissements');

  await page.goto('/demo');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('demonstration');

  await page.goto('/connexion');
  await expect(page.getByLabel('Adresse électronique')).toBeVisible();
  await shoot('connexion');

  await page.goto('/inscription');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('inscription');

  await page.goto('/mot-de-passe-oublie');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('mot-de-passe-oublie');

  await page.goto('/mentions/cgu');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('mentions-cgu');

  // ====================================================== décor d'une famille
  const email = uniqueEmail('captures-v2');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, LEVEL);

  await page.goto('/qui-joue');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('qui-joue');

  // =============================================================== l'élève
  await page.getByRole('button', { name: new RegExp(CHILD) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();

  await page.getByRole('link', { name: 'Exercices' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('entrainement');

  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await shoot('exercice-question');

  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  // Le panneau de retour par sa STRUCTURE et non par ses mots : « Bien vu ! »
  // porte une espace fine insécable posée par le helper de typographie, et un
  // test qui cherche l'espace ordinaire ne la trouve jamais.
  await expect(page.locator('.ol-feedback')).toBeVisible();
  await shoot('exercice-retour');

  await page.getByRole('link', { name: 'Cours', exact: true }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Cours' })).toBeVisible();
  await shoot('cours-bibliotheque');

  await page.locator('a.ol-resource-card').first().click();
  await expect(page.getByText('Page 1 sur')).toBeVisible();
  await shoot('lecture');

  await page.goto('/enfant');
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();
  await shoot('accueil-enfant');

  for (const screen of [
    { path: '/enfant/progres', name: 'progression-enfant' },
    { path: '/enfant/badges', name: 'badges-enfant' },
    { path: '/enfant/avatar', name: 'avatar-enfant' },
    { path: '/enfant/reglages', name: 'reglages-enfant' },
    { path: '/enfant/aide', name: 'aide-enfant' },
  ]) {
    await page.goto(screen.path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(screen.name);
  }

  // ========================================================= l'espace parent
  await page.goto('/espace-parent');
  await unlockWithPin(page, PIN);
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('espace-parent');

  for (const screen of [
    { path: '/espace-parent/enfants', name: 'parent-enfants' },
    { path: '/espace-parent/enfants/nouveau', name: 'parent-enfant-nouveau' },
    { path: '/espace-parent/abonnement', name: 'parent-abonnement' },
    { path: '/espace-parent/messages', name: 'parent-messages' },
    { path: '/espace-parent/reglages', name: 'parent-reglages' },
  ]) {
    await page.goto(screen.path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(screen.name);
  }

  // L'écran du code parental, vu comme un parent le voit en arrivant.
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: new RegExp(CHILD) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('parent-code');

  // ======================================================= l'administration
  // Dans son PROPRE navigateur : un administrateur et un parent ne peuvent pas
  // être connectés en même temps, la connexion du second effacerait le premier.
  const adminContext = await browser.newContext({
    ...(testInfo.project.use.viewport ? { viewport: testInfo.project.use.viewport } : {}),
    locale: testInfo.project.use.locale ?? 'fr-FR',
  });
  const adminPage = await adminContext.newPage();

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);

  for (const screen of ADMIN_SCREENS) {
    await adminPage.goto(screen.path);
    await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
    await shootOn(adminPage, screen.name);
  }

  // L'éditeur d'une leçon : le seul écran d'administration qui a un aperçu.
  await adminPage.goto('/admin/lecons');
  const edit = adminPage.getByRole('link', { name: 'Modifier' }).first();
  if (await edit.isVisible()) {
    await edit.click();
    await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
    await shootOn(adminPage, 'admin-lecon-editeur');
  }

  await adminContext.close();
});
