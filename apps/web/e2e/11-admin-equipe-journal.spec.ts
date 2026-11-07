import { expect, test, type Page } from '@playwright/test';
import { signUpAndConfirm, staffSignIn, uniqueEmail } from './helpers';

/**
 * Équipe, journal d'audit et assistance, de bout en bout.
 *
 * Ce qu'il vérifie, au-delà du fait que « ça marche » :
 *   - on nomme quelqu'un par son ADRESSE, et seulement un compte qui existe ;
 *   - le journal s'écrit tout seul, et l'écran dit qui a fait quoi ;
 *   - l'écran d'assistance montre l'état d'un compte et JAMAIS le travail d'un
 *     enfant ;
 *   - un éditeur n'approche ni l'équipe, ni le journal.
 */

const ADMIN = 'admin@overlearn.test';
const EDITOR = 'editeur@overlearn.test';

const inMain = (page: Page) => page.locator('#contenu');

/**
 * Connexion d'équipe : mot de passe PUIS second facteur.
 *
 * Depuis la phase 3d, `is_staff()` exige `aal2`. Sans ce second passage, un
 * éditeur ne verrait aucun brouillon et n'écrirait rien — les tests ci-dessous
 * échoueraient tous, et pour la bonne raison.
 */
async function signInAs(page: Page, email: string, password: string): Promise<void> {
  await staffSignIn(page, email, password);
}

test('on ne nomme pas une adresse sans compte', async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/equipe');
  await expect(page.getByRole('heading', { level: 1, name: 'Équipe' })).toBeVisible();

  await inMain(page).getByLabel('Adresse électronique').fill('personne.inconnue@overlearn.test');
  await inMain(page).getByLabel('Rôle').selectOption('editor');
  await inMain(page).getByRole('button', { name: 'Donner ce rôle' }).click();

  // On ne crée pas de compte à la place de quelqu'un : il faudrait choisir son
  // mot de passe, donc le connaître.
  await expect(page.getByText(/La personne doit d'abord s'inscrire/)).toBeVisible();
});

test("nommer un membre l'inscrit au journal", async ({ page }) => {
  // Un vrai compte, créé par le parcours d'inscription : c'est la condition
  // pour recevoir un rôle.
  const email = uniqueEmail('futur.editeur');
  await signUpAndConfirm(page, email);
  await page.context().clearCookies();

  await signInAs(page, ADMIN, 'demo-admin');
  await page.goto('/admin/equipe');

  await inMain(page).getByLabel('Adresse électronique').fill(email);
  await inMain(page).getByLabel('Rôle').selectOption('support');
  await inMain(page).getByRole('button', { name: 'Donner ce rôle' }).click();
  await expect(page.getByText('Rôle attribué.')).toBeVisible();

  await expect(page.getByRole('heading', { name: email })).toBeVisible();

  // Le journal l'a inscrit sans qu'aucun écran ait eu à y penser, avec son
  // auteur.
  await page.goto('/admin/journal');
  const entry = page.locator('div.ol-card', { hasText: 'Rôle attribué' }).first();
  await expect(entry).toBeVisible();
  await expect(entry.getByText(`Par ${ADMIN}`)).toBeVisible();

  // Puis on le retire, pour ne pas laisser un rôle derrière soi.
  await page.goto('/admin/equipe');
  await page
    .locator('div.ol-card', { hasText: email })
    .getByRole('button', { name: "Retirer de l'équipe" })
    .click();
  await expect(page.getByText('Rôle retiré.')).toBeVisible();
});

test('un changement de réglage apparaît au journal', async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/reglages');
  const card = page.locator('form', {
    has: page.getByRole('heading', { name: 'attempts_abandon_after_minutes' }),
  });
  await card.getByLabel('Texte affiché').fill('15');
  await card.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

  await page.goto('/admin/journal');
  const entry = page.locator('div.ol-card', { hasText: 'Réglage modifié' }).first();
  await expect(entry).toBeVisible();
  await expect(entry.getByText('attempts_abandon_after_minutes')).toBeVisible();

  // Remise à dix, la valeur du produit.
  await page.goto('/admin/reglages');
  const back = page.locator('form', {
    has: page.getByRole('heading', { name: 'attempts_abandon_after_minutes' }),
  });
  await back.getByLabel('Texte affiché').fill('10');
  await back.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
});

test("l'assistance voit l'état d'un compte, jamais le travail de l'enfant", async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/familles');
  await inMain(page).getByLabel('Adresse électronique du parent').fill('parent.a@overlearn.test');
  await inMain(page).getByRole('button', { name: 'Afficher' }).click();

  // L'état du compte : consentement, abonnement, profils.
  await expect(page.getByRole('heading', { name: 'Famille A (test)' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Profils enfants' })).toBeVisible();
  await expect(page.getByText('Lina')).toBeVisible();

  // Et rien du travail de l'enfant : aucune de ces notions n'a sa place ici.
  await expect(page.getByText(/bonne réponse|tentative|badge gagné/i)).toBeHidden();

  // La consultation est elle-même tracée.
  await page.goto('/admin/journal');
  await expect(
    page.locator('div.ol-card', { hasText: 'Dossier famille consulté' }).first(),
  ).toBeVisible();
});

test("une adresse inconnue n'est pas une erreur", async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/familles?q=inconnue.totale@overlearn.test');
  await expect(page.getByText('Aucun compte avec cette adresse.')).toBeVisible();
});

test("un éditeur n'approche ni l'équipe ni le journal", async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  await page.goto('/admin/equipe');
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);

  await page.goto('/admin/journal');
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);

  await page.goto('/admin/familles');
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);

  // Mais il garde l'administration du contenu : c'est son travail.
  await page.goto('/admin/exercices');
  await expect(page.getByRole('heading', { level: 1, name: 'Exercices' })).toBeVisible();
});
