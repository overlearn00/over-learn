import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
} from '../e2e/helpers';

/**
 * Captures des écrans de la phase 2a, dans l'ordre du parcours de l'enfant.
 *
 * Le niveau 4e est celui du jeu de démonstration : c'est là que vivent les
 * exercices publiés et le texte thématique.
 */

const DIRECTORY = join(process.cwd(), '..', '..', 'docs', 'screens', 'phase-2a');
const PIN = '6392';

test('captures des écrans de la phase 2a', async ({ page }, testInfo) => {
  const width = testInfo.project.use.viewport?.width ?? 0;
  mkdirSync(DIRECTORY, { recursive: true });

  let index = 0;
  const shoot = async (name: string): Promise<void> => {
    index += 1;
    const number = String(index).padStart(2, '0');
    await page.screenshot({
      path: join(DIRECTORY, `${number}-${name}-${width}.png`),
      fullPage: true,
    });
  };

  const email = uniqueEmail('captures-2a');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, 'Lina', '4e');

  // --- Mode enfant ---------------------------------------------------------
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Lina/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Lina !' })).toBeVisible();
  await shoot('enfant-accueil');

  await page.goto('/enfant/entrainement');
  await shoot('entrainement-choix-matiere');

  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await shoot('exercice-question');

  // Un essai raté : l'erreur est annoncée, l'explication attend.
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  await shoot('exercice-essai-restant');

  // La bonne réponse : l'explication arrive.
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
  await shoot('exercice-explication');

  await page.goto('/enfant/progres');
  await shoot('enfant-progres');

  // --- Lecture -------------------------------------------------------------
  await page.goto('/enfant/lire');
  await shoot('lire-liste');

  await page.getByRole('link', { name: 'Lire' }).first().click();
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('lire-texte');

  await page.getByRole('group').first().click();
  await shoot('lire-confort');

  // --- Espace parent -------------------------------------------------------
  // Entrer en mode enfant a refermé le verrou : le code est redemandé, et
  // c'est précisément ce qu'on veut montrer sur la capture.
  await page.goto('/espace-parent/enfants');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await unlockWithPin(page, PIN);
  // Attendre la sortie du verrou : sans cela, la navigation suivante course
  // avec la soumission du formulaire et retombe sur l'écran du code.
  await expect(page).not.toHaveURL(/\/espace-parent\/verrou/);

  await page.goto('/espace-parent/enfants');
  await page.getByRole('link', { name: 'Voir la progression' }).first().click();
  await expect(page.getByRole('heading', { name: 'Progression de Lina' })).toBeVisible();
  await shoot('parent-progression');
});
