import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  signIn,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
} from './helpers';

/**
 * Le code parental : verrouillage après cinq erreurs, et sortie de secours par
 * le mot de passe.
 *
 * Le comptage des échecs est en base (`verify_parent_pin`). Ce test le montre
 * côté interface : on recharge la page entre les essais, ce qui remettrait à
 * zéro n'importe quel compteur écrit dans le navigateur.
 */
test('cinq codes faux verrouillent, le mot de passe rouvre', async ({ page }) => {
  const email = uniqueEmail('verrou');
  const pin = '2468';

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, pin);
  await addFirstChild(page, 'Imane', '6e');

  // On va chercher la porte : sortir du mode enfant referme le verrou.
  await page.getByRole('button', { name: /Imane/ }).click();
  // Design v2 : la sortie est dans le menu de profil, derrière l'avatar et le
  // prénom. C'est un geste d'adulte, il n'est plus posé au bas de l'accueil.
  await page.getByRole('group').filter({ hasText: 'Imane' }).getByText('Imane').click();
  await page.getByRole('button', { name: 'Sortir du mode enfant' }).click();
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);

  // Cinq essais manqués. Chacun repart d'une page PROPRE (sans `?e=` dans
  // l'URL) : c'est ce qui rend l'assertion fiable, puisque le message ne peut
  // alors venir que du nouvel essai. Et c'est aussi la démonstration
  // recherchée — si le compteur vivait côté navigateur, repartir d'une page
  // neuve le remettrait à zéro et le verrou n'arriverait jamais.
  //
  // LE CINQUIÈME ÉCHEC ANNONCE LUI-MÊME LE VERROU (recette du 11 novembre
  // 2026, n° 22). Il répondait « Code incorrect. » comme les autres, et le
  // parent n'apprenait qu'il était bloqué qu'en réessayant une sixième fois —
  // entre les deux, il cherchait son code.
  //
  // Le choix d'origine était de ne rien dire, pour ne pas souffler « tu y
  // étais presque ». L'essai suivant le révèle de toute façon : on a gagné
  // une minute d'agacement, pas une minute de sécurité.
  for (let attempt = 1; attempt <= 4; attempt += 1) {
    await page.goto('/espace-parent/verrou');
    await unlockWithPin(page, '0000');
    await expect(page.getByRole('status')).toContainText('Code incorrect');
  }

  await page.goto('/espace-parent/verrou');
  await unlockWithPin(page, '0000');
  await expect(page.getByRole('status')).toContainText('bloqué');

  // Et même le BON code est refusé pendant le verrouillage.
  await page.goto('/espace-parent/verrou');
  await unlockWithPin(page, pin);
  await expect(page.getByRole('status')).toContainText('bloqué');

  // Sortie de secours : on se reconnecte, donc la base voit une connexion de
  // moins de cinq minutes, et accepte un nouveau code.
  await page.goto('/espace-parent/code/oublie');
  await expect(page.getByRole('heading', { name: 'Code parental oublié' })).toBeVisible();

  // L'appareil sort d'un mode enfant : la page n'offre que la reconnexion.
  await expect(page.getByLabel('Nouveau code', { exact: true })).toHaveCount(0);

  await signIn(page, email);
  // La reconnexion doit être TERMINÉE : `click` rend la main avant la réponse,
  // et naviguer aussitôt l'abandonnerait en vol.
  await expect(page).toHaveURL(/\/qui-joue/);
  await page.goto('/espace-parent/code/oublie');

  await page.getByLabel('Nouveau code', { exact: true }).fill('1357');
  await page.getByLabel('Confirmer le code').fill('1357');
  await page.getByRole('button', { name: 'Réinitialiser le code' }).click();

  await expect(page.getByRole('status')).toContainText('Nouveau code parental enregistré');

  // Le verrou est tombé avec l'ancien code : le nouveau ouvre la porte.
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Imane/ }).click();
  // Design v2 : la sortie est dans le menu de profil, derrière l'avatar et le
  // prénom. C'est un geste d'adulte, il n'est plus posé au bas de l'accueil.
  await page.getByRole('group').filter({ hasText: 'Imane' }).getByText('Imane').click();
  await page.getByRole('button', { name: 'Sortir du mode enfant' }).click();
  await unlockWithPin(page, '1357');
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();
});
