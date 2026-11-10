import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  enterChildMode,
  signUpAndConfirm,
  uniqueEmail,
} from './helpers';

/**
 * L'APPLICATION DE L'ÉLÈVE, DESIGN V2.
 *
 * Trois choses qui ne se voient pas sur une capture d'écran :
 *
 *   - les six sorties de l'accueil tiennent dans UN menu, et la sortie du mode
 *     enfant y est toujours atteignable. Un menu qui cache la sortie serait
 *     pire que six boutons en bas de page ;
 *   - les cartes de réponse dépassent la cible tactile de la charte. C'est une
 *     mesure, pas une impression : 44 px est le plancher, et un doigt d'enfant
 *     de huit ans ne vise pas un rond de 20 px ;
 *   - le raccourci clavier choisit bien la bonne réponse. Il est écrit sur la
 *     carte, donc il doit marcher.
 */

/**
 * Ce fichier porte un « b » : il doit tourner AVANT `15-contenu-demo`, qui
 * supprime le contenu de démonstration. Les cartes de réponse ont besoin d'un
 * exercice publié ; après la suppression, il n'y en a plus un seul.
 *
 * Et il crée SA PROPRE famille plutôt que d'emprunter celle du jeu de
 * démonstration : un parcours qui dépend de l'état laissé par quatre-vingts
 * tests avant lui n'échoue jamais pour la raison qu'il affiche.
 */
async function freshChild(page: Page, firstName: string): Promise<void> {
  await signUpAndConfirm(page, uniqueEmail('enfant-v2'));
  await acceptConsent(page);
  await createPin(page, '4821');
  await addFirstChild(page, firstName, '4e');
  await enterChildMode(page, firstName);
}

test('le menu de profil garde la sortie du mode enfant à portée', async ({ page }) => {
  await freshChild(page, 'Lina');

  // Fermé, le menu ne laisse échapper aucune de ses entrées : ni au clavier,
  // ni au lecteur d'écran. On vise la SORTIE, qui n'existe que là — « Mes
  // badges » a aussi sa carte dans la colonne latérale, et la trouver ne
  // prouverait rien.
  await expect(page.getByRole('button', { name: 'Sortir du mode enfant' })).toHaveCount(0);
  await expect(page.getByRole('link', { name: 'Confort de lecture' })).toHaveCount(0);

  await page.getByRole('group').filter({ hasText: 'Lina' }).getByText('Lina').click();

  const menu = page.locator('.ol-profile-menu .ol-menu__panel');
  for (const entry of ['Confort de lecture', 'Mon avatar', 'Mes badges']) {
    await expect(menu.getByRole('link', { name: entry })).toBeVisible();
  }

  /*
   * L'AIDE N'EST PAS DANS LE MENU, ET C'EST LE POINT.
   *
   * Elle reste un bouton visible de l'accueil : une aide qu'il faut d'abord
   * trouver ne sert à personne, et c'est le seul lien de l'écran dont on peut
   * avoir besoin dans l'urgence. Apostrophe DROITE, comme tout le corpus
   * `ui_strings`.
   */
  await expect(menu.getByRole('link', { name: "Besoin d'aide ?" })).toHaveCount(0);
  await expect(page.getByRole('link', { name: "Besoin d'aide ?" })).toBeVisible();
  await expect(menu.getByRole('link', { name: "Changer d'enfant" })).toBeVisible();
  await expect(menu.getByRole('button', { name: 'Sortir du mode enfant' })).toBeVisible();
});

test('les cartes de réponse dépassent la cible tactile, et le clavier les choisit', async ({
  page,
}) => {
  await freshChild(page, 'Lina');

  await page.goto('/enfant/entrainement?matiere=francais');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();

  const cards = page.locator('.ol-answer');
  await expect(cards.first()).toBeVisible();

  // 44 px est le plancher de la charte ; les cartes visent plus haut.
  const box = await cards.first().boundingBox();
  expect(box?.height ?? 0).toBeGreaterThanOrEqual(56);

  // Le chiffre écrit sur la carte est son raccourci.
  await page.keyboard.press('2');
  await expect(page.getByRole('radio').nth(1)).toBeChecked();
  await page.keyboard.press('1');
  await expect(page.getByRole('radio').first()).toBeChecked();
  await expect(page.getByRole('radio').nth(1)).not.toBeChecked();
});

test("l'explication arrive avec l'avatar, juste ou faux", async ({ page }) => {
  await freshChild(page, 'Lina');

  await page.goto('/enfant/entrainement?matiere=francais');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();

  // Premier essai raté : pas encore d'explication, il reste un essai.
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();

  // Second essai : le panneau de retour, sa couleur d'état, et l'avatar.
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  const panel = page.locator('.ol-feedback');
  await expect(panel).toHaveClass(/ol-feedback--success/);
  await expect(panel.getByText('Bien vu !')).toBeVisible();
  await expect(panel.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
  await expect(panel.locator('.ol-avatar')).toBeVisible();
});
