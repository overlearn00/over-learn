import { expect, test, type Page } from '@playwright/test';
import {
  confirmAction,
  STRONG_PASSWORD,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
  waitForEmailLink,
} from './helpers';

/**
 * Équipe, journal d'audit et assistance, de bout en bout.
 *
 * Ce qu'il vérifie, au-delà du fait que « ça marche » :
 *   - on invite quelqu'un par son ADRESSE, et le lien reçu le mène de son mot
 *     de passe à son second facteur, sans passer par le parcours parent ;
 *   - une adresse qui a déjà un compte reçoit son rôle, sans courriel ;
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

test('une invitation mène au mot de passe puis au second facteur', async ({ page }) => {
  const email = uniqueEmail('invitee.editrice');

  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/equipe');
  await expect(page.getByRole('heading', { level: 1, name: 'Équipe' })).toBeVisible();

  await inMain(page).getByLabel('Adresse électronique').fill(email);
  await inMain(page).getByLabel('Rôle').selectOption('editor');
  await inMain(page).getByRole('button', { name: 'Inviter un membre' }).click();

  await expect(page.getByText('Invitation envoyée, et rôle attribué.')).toBeVisible();
  // Une rangée de la table de l'équipe (phase F), et non plus une carte.
  await expect(page.getByRole('rowheader', { name: email })).toBeVisible();

  // Le lien reçu, suivi depuis un navigateur qui n'a plus la session de
  // l'administrateur : c'est ce que vit la personne invitée.
  const link = await waitForEmailLink(email);
  await page.context().clearCookies();
  await page.goto(link);

  // Rien n'est ouvert sur cet appareil : l'écran dit d'abord quel compte le
  // lien ouvre (ADR 0096).
  await expect(page.getByText(email)).toBeVisible();
  await page.getByRole('button', { name: 'Continuer' }).click();

  // Elle pose son mot de passe. Personne d'autre ne l'a choisi pour elle.
  await expect(page).toHaveURL(/nouveau-mot-de-passe/);
  await page.getByLabel('Mot de passe', { exact: true }).fill(STRONG_PASSWORD);
  await page.getByLabel('Confirmer le mot de passe').fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Enregistrer le mot de passe' }).click();

  // Et elle arrive sur son second facteur, PAS sur le consentement parental :
  // sans `aal2`, `is_staff()` répond faux et l'administration reste fermée.
  await expect(page).toHaveURL(/\/admin\/securite/);
  await expect(page.getByRole('heading', { level: 1, name: 'Second facteur' })).toBeVisible();
});

test("une adresse déjà inscrite reçoit son rôle, et le journal l'inscrit", async ({ page }) => {
  // Un vrai compte, créé par le parcours d'inscription : c'est la condition
  // pour recevoir un rôle.
  const email = uniqueEmail('futur.editeur');
  await signUpAndConfirm(page, email);
  await page.context().clearCookies();

  await signInAs(page, ADMIN, 'demo-admin');
  await page.goto('/admin/equipe');

  await inMain(page).getByLabel('Adresse électronique').fill(email);
  await inMain(page).getByLabel('Rôle').selectOption('support');
  await inMain(page).getByRole('button', { name: 'Inviter un membre' }).click();

  // Aucun courriel ne part : le compte existe déjà, il n'y a qu'un rôle à
  // donner.
  await expect(page.getByText('Rôle attribué.')).toBeVisible();

  await expect(page.getByRole('rowheader', { name: email })).toBeVisible();

  // Le journal l'a inscrit sans qu'aucun écran ait eu à y penser, avec son
  // auteur.
  await page.goto('/admin/journal');
  // La table du journal porte l'auteur dans sa colonne « Qui » : l'adresse
  // seule, sans la tournure « Par … » que la carte écrivait (phase F).
  const entry = page.locator('tbody tr', { hasText: 'Rôle attribué' }).first();
  await expect(entry).toBeVisible();
  await expect(entry.getByText(ADMIN)).toBeVisible();

  // Puis on le retire, pour ne pas laisser un rôle derrière soi.
  await page.goto('/admin/equipe');
  await confirmAction(page.locator('tbody tr', { hasText: email }), "Retirer de l'équipe", email);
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
  // Repérée par la CLÉ du réglage et non par l'action : d'autres tests
  // modifient des réglages en parallèle, et « la dernière ligne Réglage
  // modifié » n'est pas forcément la nôtre.
  const entry = page.locator('tbody tr', { hasText: 'attempts_abandon_after_minutes' }).first();
  await expect(entry).toBeVisible();
  await expect(entry.getByText('Réglage modifié')).toBeVisible();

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
    page.locator('tbody tr', { hasText: 'Dossier famille consulté' }).first(),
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
