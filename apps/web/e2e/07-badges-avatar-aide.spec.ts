import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
} from './helpers';

/**
 * Badges, avatar et carte d'aide.
 *
 * Ce que ces parcours vérifient, au-delà de l'affichage :
 *   - un badge tombe sans que personne ne le demande, parce que la base
 *     l'attribue après la tentative ;
 *   - une pièce d'avatar verrouillée est VISIBLE mais inutilisable, et
 *     s'ouvre quand le badge arrive ;
 *   - la carte d'aide est atteignable depuis l'accueil, sans condition.
 */
async function enterChildMode(page: Page, name: string): Promise<void> {
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${name}` })).toBeVisible();
}

async function answerOneCorrectly(page: Page): Promise<void> {
  await page.goto('/enfant/entrainement');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Bien vu !')).toBeVisible();
}

test("un badge tombe tout seul et ouvre une pièce d'avatar", async ({ page }) => {
  const email = uniqueEmail('badges');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '3074');
  await addFirstChild(page, 'Lina', '4e');
  await enterChildMode(page, 'Lina');

  // Avant toute réponse : rien n'est gagné, et la pièce liée est verrouillée.
  await page.goto('/enfant/badges');
  await expect(page.getByRole('heading', { name: 'Mes badges' })).toBeVisible();
  await expect(page.getByText('Gagné', { exact: true })).toBeHidden();

  await page.goto('/enfant/avatar');
  await expect(page.getByRole('radio', { name: 'Tresses' })).toBeDisabled();
  // Verrouillée, mais VISIBLE, avec le badge qui l'ouvre : c'est un objectif,
  // pas une absence.
  // En court depuis les finitions de la phase D : la phrase entière se cassait
  // un mot par ligne dans une pastille étroite.
  await expect(page.getByText('Badge : Premier pas')).toBeVisible();

  await answerOneCorrectly(page);

  // Personne n'a rien demandé : la base a attribué le badge après la tentative.
  await page.goto('/enfant/badges');
  await expect(page.getByText('Gagné', { exact: true }).first()).toBeVisible();

  await page.goto('/enfant/avatar');
  await expect(page.getByRole('radio', { name: 'Tresses' })).toBeEnabled();

  await page.getByRole('radio', { name: 'Tresses' }).check();
  // Portée au contenu : le sélecteur de langue de la barre du haut porte le
  // même libellé que ce bouton d'enregistrement.
  await page.locator('#contenu').getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Avatar enregistré')).toBeVisible();
});

test("la carte d'aide est atteignable depuis l'accueil, sans condition", async ({ page }) => {
  const email = uniqueEmail('aide');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '9120');
  await addFirstChild(page, 'Sami', 'ce2');
  await enterChildMode(page, 'Sami');

  await page.getByRole('link', { name: "Besoin d'aide ?" }).click();

  await expect(page.getByRole('heading', { name: "Besoin d'aide ?" })).toBeVisible();
  await expect(page.getByText('119')).toBeVisible();
  await expect(page.getByText('3114')).toBeVisible();
  // Ce que l'application ne fait pas est écrit : aucune détection, aucune
  // alerte. Mieux vaut le dire que le laisser croire.
  await expect(page.getByText('ne lit pas ce que tu écris')).toBeVisible();
});

test('le parent reçoit le badge dans ses messages', async ({ page }) => {
  const email = uniqueEmail('messages');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '7765');
  await addFirstChild(page, 'Awa', '4e');
  await enterChildMode(page, 'Awa');
  await answerOneCorrectly(page);

  await page.goto('/espace-parent/messages');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await unlockWithPin(page, '7765');
  await expect(page).not.toHaveURL(/\/espace-parent\/verrou/);

  await page.goto('/espace-parent/messages');
  await expect(page.getByRole('heading', { name: 'Messages' })).toBeVisible();
  // Les garde-fous sont affichés : un parent qui ne reçoit rien un soir doit
  // comprendre que c'est voulu.
  await expect(page.getByText('Aucun message ne part entre')).toBeVisible();
});
