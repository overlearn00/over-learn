import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  answerOneCorrectly,
  createPin,
  DEMO_ADMIN,
  enterChildMode,
  openParentSpace,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
} from '../e2e/helpers';

/**
 * CAPTURES DE LA DESIGN V0 — les trois thèmes, les six écrans demandés.
 *
 * Les six écrans : accueil public, connexion, accueil enfant, un exercice avec
 * son explication, espace parent, tableau de bord d'administration. Chacun en
 * 375 px et en 1280 px, pour chacun des trois thèmes, soit 36 fichiers.
 *
 * Le nom de fichier commence par le thème, puis le numéro d'écran : le dossier
 * se lit donc thème par thème, ce qui est l'ordre dans lequel on compare trois
 * directions. L'inverse (écran par écran) obligerait à chercher.
 *
 * Décor créé UNE fois, puis les thèmes bouclent dessus. Recréer une famille par
 * thème coûterait trois inscriptions et surtout donnerait trois jeux de données
 * différents : la comparaison ne porterait plus seulement sur les couleurs.
 *
 * Deux contextes de navigateur, parce qu'un administrateur et un parent ne
 * peuvent pas être connectés en même temps dans le même navigateur — la
 * connexion du second effacerait la session du premier.
 */

const DIRECTORY = join(process.cwd(), '..', '..', 'docs', 'screens', 'design-v0');
const PIN = '5193';
const CHILD = 'Awa';
/** Le contenu de démonstration (`supabase/seed.sql`) est publié en 4e. */
const LEVEL = '4e';
const THEMES = ['a', 'b', 'c'] as const;
const COOKIE = 'ol_design_theme';

test('captures des trois thèmes de la design v0', async ({ page, browser }, testInfo) => {
  const width = testInfo.project.use.viewport?.width ?? 0;
  const locale = testInfo.project.use.locale ?? 'fr-FR';
  const viewport = testInfo.project.use.viewport ?? null;
  const baseURL = testInfo.project.use.baseURL ?? '';
  mkdirSync(DIRECTORY, { recursive: true });

  const shoot = async (theme: string, order: number, name: string): Promise<void> => {
    const number = String(order).padStart(2, '0');
    await page.screenshot({
      path: join(DIRECTORY, `${theme}-${number}-${name}-${width}.png`),
      fullPage: true,
    });
  };

  /** Le thème vit dans un cookie non signé : le poser suffit à changer la page. */
  const useTheme = async (theme: string): Promise<void> => {
    await page.context().addCookies([{ name: COOKIE, value: theme, url: baseURL }]);
  };

  // --- Décor : une famille avec un enfant --------------------------------
  const email = uniqueEmail('design-v0');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, LEVEL);

  // --- Les cinq écrans accessibles au parent et à l'enfant ---------------
  for (const theme of THEMES) {
    await useTheme(theme);

    // La page de choix elle-même : elle sert de preuve que les trois thèmes
    // existent côte à côte, en clair comme en sombre.
    await page.goto('/dev/themes');
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(theme, 0, 'dev-themes');

    await page.goto('/');
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(theme, 1, 'accueil');

    await page.goto('/connexion');
    await expect(page.getByLabel('Adresse électronique')).toBeVisible();
    await shoot(theme, 2, 'connexion');

    await enterChildMode(page, CHILD);
    await shoot(theme, 3, 'accueil-enfant');

    // Un exercice AVEC son explication : c'est l'explication qui est la
    // promesse du produit, donc la capture doit la montrer, pas seulement la
    // question.
    await answerOneCorrectly(page);
    await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
    await shoot(theme, 4, 'exercice-explication');

    await openParentSpace(page, '/espace-parent', PIN);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(theme, 5, 'espace-parent');
  }

  // --- Administration, dans son propre navigateur ------------------------
  const adminContext = await browser.newContext({ viewport, locale });
  const adminPage = await adminContext.newPage();

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);

  for (const theme of THEMES) {
    await adminContext.addCookies([{ name: COOKIE, value: theme, url: baseURL }]);
    await adminPage.goto('/admin');
    await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
    await adminPage.screenshot({
      path: join(DIRECTORY, `${theme}-06-admin-${width}.png`),
      fullPage: true,
    });
  }

  await adminContext.close();
});
