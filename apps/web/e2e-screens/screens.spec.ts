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
  waitForEmailLink,
} from '../e2e/helpers';

/**
 * Captures d'écran de tous les écrans de la phase 1, dans l'ordre du parcours.
 *
 * Le fichier porte la largeur dans son nom (375 ou 1280) : l'audit doit pouvoir
 * comparer les deux côte à côte sans ouvrir d'outil.
 */

const DIRECTORY = join(process.cwd(), '..', '..', 'docs', 'screens', 'phase-1');
const PIN = '4728';

test('captures de tous les écrans', async ({ page }, testInfo) => {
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

  const email = uniqueEmail('captures');

  // --- Écrans publics ------------------------------------------------------
  await page.goto('/');
  await shoot('accueil');

  await page.goto('/mentions/cgu');
  await shoot('cgu');

  await page.goto('/mentions/confidentialite');
  await shoot('confidentialite');

  await page.goto('/connexion');
  await shoot('connexion');

  await page.goto('/mot-de-passe-oublie');
  await shoot('mot-de-passe-oublie');

  await page.goto('/inscription');
  await shoot('inscription');

  // --- Inscription et mise en route ---------------------------------------
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe').fill('mot-de-passe-de-test-1');
  await page.getByRole('button', { name: 'Créer le compte' }).click();
  await expect(page.getByRole('heading', { name: 'Vérifiez votre boîte' })).toBeVisible();
  await shoot('verifier-courriel');

  await page.goto(await waitForEmailLink(email));
  await expect(page.getByRole('heading', { name: 'Avant de commencer' })).toBeVisible();
  await shoot('consentement');

  await acceptConsent(page);
  await shoot('code-parental-creation');

  await createPin(page, PIN);
  await shoot('premier-enfant');

  await addFirstChild(page, 'Fatou', 'cm2');
  await expect(page.getByRole('heading', { name: 'Qui joue ?' })).toBeVisible();
  await shoot('qui-joue');

  // --- Mode enfant ---------------------------------------------------------
  await page.getByRole('button', { name: /Fatou/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Fatou !' })).toBeVisible();
  await shoot('mode-enfant');

  // --- La porte du code ----------------------------------------------------
  await page.getByRole('button', { name: 'Sortir du mode enfant' }).click();
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();
  await shoot('verrou-code-parental');

  // Un code faux, pour montrer le message d'erreur tel qu'il s'affiche.
  await unlockWithPin(page, '0000');
  await expect(page.getByRole('status')).toContainText('Code incorrect');
  await shoot('verrou-code-faux');

  await unlockWithPin(page, PIN);

  // --- Espace parent -------------------------------------------------------
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();
  await shoot('espace-parent');

  await page.goto('/espace-parent/enfants');
  await shoot('enfants-liste');

  await page.goto('/espace-parent/enfants/nouveau');
  await shoot('enfant-ajout');

  await page.goto('/espace-parent/enfants');
  await page.getByRole('link', { name: 'Modifier' }).first().click();
  await shoot('enfant-modification');

  await page.goto('/espace-parent/reglages');
  await shoot('reglages');

  await page.goto('/espace-parent/code');
  await shoot('code-changement');

  await page.goto('/espace-parent/code/oublie');
  await shoot('code-oublie');

  // --- Nouveau mot de passe, par le lien reçu ------------------------------
  // `waitForEmailLink` rend le message le plus récent de cette adresse : ici
  // celui de réinitialisation, et non la confirmation d'inscription.
  await page.goto('/mot-de-passe-oublie');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByRole('button', { name: 'Envoyer le lien' }).click();
  await expect(page.getByRole('status')).toContainText('le lien vient de partir');
  await shoot('mot-de-passe-oublie-envoye');

  await page.goto(await waitForEmailLink(email));
  await expect(page.getByRole('heading', { name: 'Nouveau mot de passe' })).toBeVisible();
  await shoot('nouveau-mot-de-passe');

  // --- Page introuvable ----------------------------------------------------
  await page.goto('/page-qui-nexiste-pas');
  await shoot('page-introuvable');
});
