import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
  userIdByEmail,
} from '../e2e/helpers';

/** Captures des écrans de la phase 2c : abonnement et paywall. */

const DIRECTORY = join(process.cwd(), '..', '..', 'docs', 'screens', 'phase-2c');
const PIN = '8347';

test('captures des écrans de la phase 2c', async ({ page }, testInfo) => {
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

  const email = uniqueEmail('captures-2c');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, 'Fanta', '4e');

  const userId = await userIdByEmail(email);

  // Pendant l'essai : l'écran d'abonnement.
  await page.goto('/espace-parent/abonnement');
  if (page.url().includes('/espace-parent/verrou')) {
    await unlockWithPin(page, PIN);
    await expect(page).not.toHaveURL(/\/espace-parent\/verrou/);
    await page.goto('/espace-parent/abonnement');
  }
  await expect(page.getByRole('heading', { level: 1, name: 'Abonnement' })).toBeVisible();
  await shoot('abonnement-essai');

  // Essai écoulé : le paywall, côté enfant.
  await adminClient()
    .from('parents')
    .update({ created_at: new Date(Date.now() - 60 * 24 * 3600 * 1000).toISOString() })
    .eq('id', userId ?? '');

  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Fanta/ }).click();
  // Attendre l'accueil enfant : l'espace parent vient d'être déverrouillé, et
  // l'entrée en mode enfant doit d'abord le refermer. Naviguer trop tôt
  // retomberait sur cette redirection.
  await expect(page.getByRole('heading', { name: 'Salut Fanta !' })).toBeVisible();
  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();
  await shoot('paywall-enfant');

  // Ce qui reste visible malgré l'expiration.
  await page.goto('/enfant/progres');
  await shoot('progres-apres-expiration');
});
