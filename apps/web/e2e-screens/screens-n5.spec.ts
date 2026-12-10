import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import {
  createTestFamily,
  DEMO_ADMIN,
  openParentSpace,
  signIn,
  staffSignIn,
  STRONG_PASSWORD,
} from '../e2e/helpers';

/**
 * CAPTURES DU LOT N5 — n'annoncer que les niveaux servis.
 *
 * Ce n'est pas un test : rien n'est vérifié ici au sens de la règle. C'est la
 * preuve qu'un audit peut regarder sans monter la base lui-même, et surtout la
 * preuve du défaut que ce lot répare :
 *
 *   1. l'écran des niveaux, les douze visibles, avec ce que la couverture dit
 *      de chacun et combien d'enfants il porte ;
 *   2. le même écran après avoir FERMÉ la Première ;
 *   3. la fiche d'un enfant inscrit à la Première fermée : son niveau est
 *      toujours là, sélectionné, et une phrase l'explique au parent.
 *
 * La troisième est celle qui compte. Sans elle, on ne saurait pas si fermer un
 * niveau déplace l'enfant qui s'y trouve — et c'est précisément ce que faisait
 * la version précédente de cette page.
 *
 * LA FAMILLE PORTE LA LARGEUR DANS SON ADRESSE. Ce fichier est joué par les
 * deux projets de `playwright.screens.config.ts` (375 px puis 1280 px) contre
 * la MÊME base : deux familles de même adresse se refuseraient à la seconde
 * exécution. Fermer la Première, en revanche, est idempotent.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'n5');

const LEVEL_CODE = '1ere';
const LEVEL_LABEL = 'Première';
const PIN = '4321';

test('captures du lot N5 : les niveaux annoncés', async ({ page }, testInfo) => {
  mkdirSync(DIRECTORY, { recursive: true });

  const width = testInfo.project.use.viewport?.width ?? 0;
  let index = 0;

  const shoot = async (name: string): Promise<void> => {
    index += 1;
    await page.screenshot({
      path: join(DIRECTORY, `${String(index).padStart(2, '0')}-${name}-${width}.png`),
      fullPage: true,
    });
  };

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  // Une famille dont l'enfant est en Première : c'est son niveau qu'on va
  // fermer, et sa fiche qui sert de preuve.
  await createTestFamily(page, {
    name: `Famille N5 (${width})`,
    email: `n5-${width}@overlearn.test`,
    pin: PIN,
    children: [{ firstName: 'Fatou', levelCode: LEVEL_CODE }],
  });

  await page.goto('/admin/niveaux');
  await expect(page.getByRole('heading', { level: 1, name: 'Niveaux scolaires' })).toBeVisible();
  await shoot('niveaux-les-douze');

  // Fermer la Première. `uncheck` est idempotent : la seconde largeur rejoue
  // la même marche sur une base où elle est déjà fermée.
  await page.goto(`/admin/niveaux?modifier=${LEVEL_CODE}`);
  const form = page.locator('div.ol-card');
  await form.getByLabel('Proposé aux familles').uncheck();
  await form.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByRole('status')).toContainText('Modifications enregistrées');
  await shoot('niveaux-la-premiere-fermee');

  // ------------------------------------------------------------------ famille
  // Le parent de l'enfant inscrite au niveau fermé. On change de compte en
  // vidant les cookies — plus court qu'un parcours de déconnexion, et sans
  // rapport avec ce que ces captures montrent (même geste que
  // `e2e/09-admin-contenu.spec.ts`).
  await page.context().clearCookies();
  await signIn(page, `n5-${width}@overlearn.test`, STRONG_PASSWORD);
  // ATTENDRE LA REDIRECTION. `signIn` clique et rend la main : le `goto` qui
  // suit partait avant que le cookie de session soit posé, l'application
  // renvoyait sur /connexion, et la marche attendait un lien « Modifier » sur
  // un écran de connexion — trois minutes, puis l'échec (exécution
  // 48665196128). Même attente que `e2e/13-simulation.spec.ts`.
  await page.waitForURL(/\/(qui-joue|espace-parent|apres-connexion|bienvenue)/);
  await openParentSpace(page, '/espace-parent/enfants', PIN);

  await page.getByRole('link', { name: 'Modifier' }).first().click();
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();

  // LA PREUVE : le niveau fermé est toujours proposé dans SA fiche, et c'est
  // lui qui est sélectionné.
  await expect(page.getByLabel('Niveau scolaire')).toHaveValue(LEVEL_CODE);
  await expect(page.getByLabel('Niveau scolaire')).toContainText(LEVEL_LABEL);
  await shoot('fiche-enfant-niveau-ferme');
});
