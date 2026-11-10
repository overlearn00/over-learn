import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  answerOneCorrectly,
  createPin,
  enterChildMode,
  openParentSpace,
  signUpAndConfirm,
  uniqueEmail,
} from './helpers';

/**
 * PHASE E — L'ESPACE PARENT.
 *
 * Ce fichier porte un « c » pour tourner AVANT `15-contenu-demo`, qui efface le
 * contenu de démonstration : la carte d'enfant a besoin d'une série jouée.
 *
 * Ce qui est vérifié : que la carte dit ce que l'enfant a vraiment fait — les
 * mêmes chiffres que son écran, puisque c'est la même fonction —, et que l'écran
 * du code parental dit pourquoi il est là.
 */
test("la carte d'un enfant montre sa série, sa matière et son badge", async ({ page }) => {
  const pin = '6142';
  await signUpAndConfirm(page, uniqueEmail('parent-e'));
  await acceptConsent(page);
  await createPin(page, pin);
  await addFirstChild(page, 'Lina', '4e');

  // Avant toute activité : la carte le dit, sans zéro trompeur.
  await openParentSpace(page, '/espace-parent', pin);
  const card = page.locator('.ol-child-card', { hasText: 'Lina' });
  await expect(card.getByText('Pas encore de série.')).toBeVisible();

  // L'enfant joue une question.
  await enterChildMode(page, 'Lina');
  await answerOneCorrectly(page);

  // Le parent revient : le code est demandé, et l'écran dit pourquoi.
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();
  await expect(page.getByText("Vous ouvrez l'espace parent.")).toBeVisible();
  await expect(page.getByText('Le mode enfant a été ouvert sur cet appareil')).toBeVisible();
  await expect(page.getByRole('link', { name: 'Revenir au mode enfant' })).toBeVisible();

  await openParentSpace(page, '/espace-parent', pin);

  await expect(card.getByText('Dernière série')).toBeVisible();
  // L'anneau de français, avec sa phrase : une question commencée, une trouvée.
  await expect(card.getByRole('img', { name: /Français.*1 bonne réponse sur 1/ })).toBeVisible();
  // Le badge tombé à la première bonne réponse.
  await expect(card.getByText('Premier pas')).toBeVisible();
});

test('un compte sans enfant voit un état vide qui dit quoi faire', async ({ page }) => {
  const pin = '7253';
  await signUpAndConfirm(page, uniqueEmail('parent-vide'));
  await acceptConsent(page);
  await createPin(page, pin);
  // L'ajout du premier enfant est proposé à la mise en route : on attend
  // d'y être (le code est bien enregistré), puis on va voir l'espace parent
  // sans le faire.
  await expect(page.getByRole('heading', { name: 'Ajouter un premier enfant' })).toBeVisible();
  await openParentSpace(page, '/espace-parent', pin);

  await expect(
    page.getByRole('heading', { name: "Aucun profil enfant pour l'instant" }),
  ).toBeVisible();
  await expect(page.getByRole('link', { name: 'Ajouter un enfant' })).toBeVisible();
});
