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

/** Captures des écrans de la phase 2b : avatar, badges, aide, messages. */

const DIRECTORY = join(process.cwd(), '..', '..', 'docs', 'screens', 'phase-2b');
const PIN = '5281';

test('captures des écrans de la phase 2b', async ({ page }, testInfo) => {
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

  const email = uniqueEmail('captures-2b');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, 'Lina', '4e');

  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Lina/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Lina !' })).toBeVisible();
  await shoot('enfant-accueil');

  // Avant tout badge : pièces verrouillées visibles.
  await page.goto('/enfant/avatar');
  await shoot('avatar-verrouille');

  await page.goto('/enfant/badges');
  await shoot('badges-a-gagner');

  await page.goto('/enfant/aide');
  await shoot('carte-aide');

  // Une bonne réponse : le badge tombe, la pièce s'ouvre.
  await page.goto('/enfant/entrainement');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText("C'est juste !")).toBeVisible();

  await page.goto('/enfant/badges');
  await shoot('badges-gagne');

  await page.goto('/enfant/avatar');
  await page.getByRole('radio', { name: 'Tresses' }).check();
  await page.locator('#contenu').getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Avatar enregistré')).toBeVisible();
  await shoot('avatar-enregistre');

  // Espace parent : les messages.
  await page.goto('/espace-parent/messages');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await unlockWithPin(page, PIN);
  await expect(page).not.toHaveURL(/\/espace-parent\/verrou/);

  await page.goto('/espace-parent/messages');
  await expect(page.getByRole('heading', { name: 'Messages' })).toBeVisible();
  await shoot('parent-messages');
});
