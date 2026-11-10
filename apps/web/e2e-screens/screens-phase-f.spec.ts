import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import { DEMO_ADMIN, staffSignIn } from '../e2e/helpers';

/**
 * CAPTURES DE LA PHASE F — l'administration en tables.
 *
 * Ce n'est pas un test : rien n'est vérifié ici. C'est la preuve qu'un audit
 * peut regarder sans monter la base lui-même — les écrans refaits, en 375 px
 * (téléphone) et en 1280 px (ordinateur).
 *
 * La sweep complète de tous les écrans du produit, avec Lighthouse, appartient
 * à la phase G. Celle-ci ne montre que ce que la phase F a changé.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'phase-f');

test('captures de la phase F', async ({ page }, testInfo) => {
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

  // L'accueil public : les questions fréquentes viennent maintenant de
  // `faq_items`, et le bandeau garde l'écran réel de l'élève tant qu'aucune
  // image n'est choisie.
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('accueil-public');

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  const screens: readonly { path: string; name: string }[] = [
    { path: '/admin', name: 'tableau-de-bord' },
    { path: '/admin/exercices', name: 'exercices' },
    { path: '/admin/textes', name: 'textes' },
    { path: '/admin/lecons', name: 'lecons' },
    { path: '/admin/medias', name: 'images' },
    { path: '/admin/matieres', name: 'matieres' },
    { path: '/admin/themes', name: 'themes' },
    { path: '/admin/badges', name: 'badges' },
    { path: '/admin/avatar', name: 'avatar' },
    { path: '/admin/textes-interface', name: 'textes-interface' },
    { path: '/admin/site', name: 'contenu-du-site' },
    { path: '/admin/faq', name: 'questions-frequentes' },
    { path: '/admin/faq?nouvelle=1', name: 'questions-frequentes-formulaire' },
    { path: '/admin/equipe', name: 'equipe' },
    { path: '/admin/journal', name: 'journal' },
  ];

  for (const screen of screens) {
    await page.goto(screen.path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await shoot(screen.name);
  }
});
