import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
  userIdByEmail,
} from './helpers';

/**
 * Le paywall, de bout en bout.
 *
 * L'essai gratuit est écoulé en vieillissant le compte avec la clé de service :
 * attendre sept jours n'est pas une option, et changer le réglage global
 * perturberait les autres parcours qui tournent en parallèle.
 *
 * Ce qui est vérifié : les exercices se ferment, la progression reste, et un
 * abonnement actif rouvre tout.
 */
async function enterChildMode(page: Page, name: string): Promise<void> {
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${name}` })).toBeVisible();
}

test("l'essai écoulé ferme les exercices sans effacer la progression", async ({ page }) => {
  const email = uniqueEmail('abonnement');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '6410');
  await addFirstChild(page, 'Fanta', '4e');

  const userId = await userIdByEmail(email);
  expect(userId).not.toBeNull();

  // Avant : l'essai court, les exercices sont ouverts.
  await enterChildMode(page, 'Fanta');
  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "S'entraîner" })).toBeVisible();
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeHidden();

  // Le compte vieillit de soixante jours : l'essai est écoulé.
  const admin = adminClient();
  await admin
    .from('parents')
    .update({ created_at: new Date(Date.now() - 60 * 24 * 3600 * 1000).toISOString() })
    .eq('id', userId ?? '');

  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();

  await page.goto('/enfant/lire');
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();

  // Ce qui a été appris reste : c'est le comportement « read_only » par défaut.
  await page.goto('/enfant/progres');
  await expect(page.getByRole('heading', { name: 'Mes progrès' })).toBeVisible();

  await page.goto('/enfant/badges');
  await expect(page.getByRole('heading', { name: 'Mes badges' })).toBeVisible();

  // Un abonnement actif rouvre tout.
  await admin.from('subscriptions').insert({
    parent_id: userId ?? '',
    status: 'active',
    child_count: 2,
    current_period_end: new Date(Date.now() + 20 * 24 * 3600 * 1000).toISOString(),
  });

  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "S'entraîner" })).toBeVisible();
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeHidden();
});

test("l'écran d'abonnement dit la vérité quand Stripe n'est pas branché", async ({ page }) => {
  const email = uniqueEmail('facturation');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '2093');
  await addFirstChild(page, 'Omar', 'ce2');

  await page.goto('/espace-parent/abonnement');
  if (page.url().includes('/espace-parent/verrou')) {
    await unlockWithPin(page, '2093');
    await expect(page).not.toHaveURL(/\/espace-parent\/verrou/);
    await page.goto('/espace-parent/abonnement');
  }

  await expect(page.getByRole('heading', { level: 1, name: 'Abonnement' })).toBeVisible();
  // L'état est une pastille depuis la phase E : le mot y est, et c'est lui qui
  // compte — jamais la couleur seule.
  await expect(page.getByText('Aucun abonnement', { exact: true })).toBeVisible();
  // Un bouton qui ne mène nulle part serait pire qu'une phrase honnête.
  await expect(page.getByText("Le paiement n'est pas encore branché")).toBeVisible();
  // La rétractation est annoncée avant l'achat, pas après.
  await expect(page.getByText('Droit de rétractation')).toBeVisible();
});
