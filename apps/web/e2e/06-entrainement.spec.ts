import { expect, test, type Page } from '@playwright/test';
import { acceptConsent, addFirstChild, createPin, signUpAndConfirm, uniqueEmail } from './helpers';

/**
 * Le parcours d'entraînement, de bout en bout.
 *
 * Ce qu'il vérifie, au-delà du fait que « ça marche » :
 *   - l'explication n'apparaît PAS tant qu'il reste un essai, sinon le second
 *     essai ne mesurerait plus rien ;
 *   - elle apparaît dès que la question est réglée, juste ou fausse ;
 *   - la progression se remplit, donc les tentatives ont bien été écrites par
 *     la base et relues par l'agrégat.
 *
 * Le contenu vient du jeu de démonstration : niveau 4e, français, deux
 * exercices publiés dont la bonne réponse est « a ».
 */
async function enterChildMode(page: Page, name: string): Promise<void> {
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${name}` })).toBeVisible();
}

test("l'explication attend que la question soit réglée", async ({ page }) => {
  const email = uniqueEmail('entrainement');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '4821');
  await addFirstChild(page, 'Lina', '4e');
  await enterChildMode(page, 'Lina');

  // La barre d'onglets de la design v1 remplace les cartes de l'accueil.
  await page.getByRole('link', { name: 'Exercices' }).click();
  await expect(page.getByRole('heading', { level: 1, name: "S'entraîner" })).toBeVisible();

  // Français : la matière du jeu de démonstration pour ce niveau.
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();

  await expect(page.getByText('Question 1 sur')).toBeVisible();

  // Premier essai raté : on annonce l'erreur, on NE donne PAS l'explication.
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeHidden();

  // Deuxième essai, le bon : l'explication arrive.
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  await expect(page.getByText('Bien vu !')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Question suivante, puis fin de série.
  await page.getByRole('link', { name: 'Question suivante' }).click();
  await expect(page.getByText('Question 2 sur')).toBeVisible();

  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Dernière question : le bouton de sortie dit « Terminer », pas « suivante ».
  await page.getByRole('button', { name: 'Terminer' }).click();

  await expect(page.getByRole('heading', { name: 'Série terminée' })).toBeVisible();

  // La progression se remplit : les tentatives ont bien été enregistrées.
  await page.goto('/enfant/progres');
  await expect(page.getByRole('heading', { name: 'Mes progrès' })).toBeVisible();
  await expect(page.getByText('Questions répondues')).toBeVisible();
});

/**
 * Le détail des réponses est fermé par défaut, côté parent.
 *
 * L'écran de progression montre des agrégats et dit pourquoi. Ce test vérifie
 * la promesse faite au parent, pas seulement la présence d'un titre.
 */
test('le parent voit des agrégats, pas chaque réponse', async ({ page }) => {
  const email = uniqueEmail('progres-parent');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '5134');
  await addFirstChild(page, 'Noé', '4e');

  await page.goto('/espace-parent/enfants');
  await page.getByRole('link', { name: 'Voir la progression' }).click();

  await expect(page.getByRole('heading', { name: 'Progression de Noé' })).toBeVisible();
  await expect(page.getByText('Aucun exercice fait pour l')).toBeVisible();
  await expect(page.getByText('pas chaque réponse')).toBeVisible();
});
