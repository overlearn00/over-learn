import { expect, test } from '@playwright/test';
import { adminClient, DEMO_ADMIN, DEMO_EDITOR, staffSignIn } from './helpers';

/**
 * LES FORMULES D'ABONNEMENT, de l'administration au site public.
 *
 * Ce qui est vérifié : qu'un prix se change depuis l'écran — et nulle part
 * ailleurs —, qu'une formule en préparation n'apparaît pas sur le site, que
 * son montant y passe par `Intl`, et qu'un éditeur n'approche pas des prix.
 *
 * Stripe n'est pas configuré dans les tests : l'écran le dit, la formule
 * s'enregistre quand même, et aucun prix n'est créé. La synchronisation, elle,
 * ne se teste pas contre le vrai Stripe ici.
 */

/**
 * Le code de la formule créée par le parcours.
 *
 * Il est calculé DANS le test, et non au chargement du module : une
 * répétition après échec rejouerait sinon le même code, trouverait la formule
 * laissée par la tentative précédente, et échouerait pour une raison qui n'a
 * rien à voir avec celle du premier échec — ce qui s'est vu sur la Recette du
 * 25 novembre, où la répétition s'est arrêtée sur un bouton introuvable.
 */
const planCode = (): string => `test-${Date.now()}`;

test('une formule se crée en préparation, se met en vente, et arrive sur le site', async ({
  page,
}) => {
  const CODE = planCode();

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  await page.goto('/admin/formules');
  await expect(
    page.getByRole('heading', { level: 1, name: "Formules d'abonnement" }),
  ).toBeVisible();
  // Les deux formules de démonstration de la migration.
  await expect(page.getByRole('heading', { name: 'Formule mensuelle' })).toBeVisible();
  await expect(page.getByText('Montant à décider')).toBeVisible();
  // Stripe n'est pas configuré et la formule mensuelle n'a jamais été
  // synchronisée : l'écran le dit. Son paiement serait refusé.
  await expect(
    page.locator('.ol-card', { hasText: 'Formule mensuelle' }).getByText('Non synchronisée'),
  ).toBeVisible();

  // Création, SANS montant : elle reste en préparation.
  await page.getByRole('link', { name: 'Nouvelle formule' }).click();
  const main = page.locator('#contenu');
  await main.getByLabel('Code', { exact: true }).fill(CODE);
  await main.getByLabel('Nom (français)').fill('Formule de test');
  await main.getByLabel('Ce que la formule contient (français)').fill('Une ligne\nUne autre');
  await main.getByRole('button', { name: 'Enregistrer la formule' }).click();
  await expect(page.getByRole('status')).toContainText('Formule enregistrée');

  // Sans montant, la mise en vente est refusée — par la base, et l'écran le dit.
  const card = main.locator('.ol-card', { hasText: 'Formule de test' });
  await card.getByRole('button', { name: 'Mettre en vente' }).click();
  await expect(
    page.getByText('Une formule sans montant ne peut pas être mise en vente'),
  ).toBeVisible();

  await page.goto('/');
  await expect(page.getByText('Formule de test')).toHaveCount(0);

  // On lui donne un montant, à la française, et on la met en vente.
  await page.goto(`/admin/formules?modifier=${CODE}`);
  await main.getByLabel('Montant', { exact: true }).fill('4,50');
  await main.getByLabel('En vente').check();
  await main.getByRole('button', { name: 'Enregistrer la formule' }).click();
  await expect(page.getByRole('status')).toContainText('Formule enregistrée');

  // Le site public la montre, montant mis en forme par `Intl`.
  await page.goto('/');
  const offer = page.locator('.ol-plan-grid > li', { hasText: 'Formule de test' });
  await expect(offer).toBeVisible();
  await expect(offer).toContainText('4,50');
  await expect(offer).toContainText('par mois');
  await expect(offer).toContainText('Une autre');

  // On la retire de la vente : les autres parcours ne doivent pas la voir.
  await page.goto('/admin/formules');
  await main
    .locator('.ol-card', { hasText: 'Formule de test' })
    .getByRole('button', { name: 'Retirer de la vente' })
    .click();

  // ON ATTEND LA CONFIRMATION avant d'aller voir le site.
  //
  // `click` rend la main dès que le clic est posé. L'action, elle, écrit en
  // base puis redirige avec son message. Partir tout de suite vers l'accueil
  // demandait donc la page pendant que le retrait était encore en vol, et
  // l'accueil montrait une formule encore en vente — ce qui a fait échouer la
  // Recette du 25 novembre 2026 sur un coureur lent. Les deux étapes
  // précédentes attendaient déjà leur message ; celle-ci avait été oubliée.
  await expect(page.getByRole('status')).toContainText('Formule enregistrée');

  await page.goto('/');
  await expect(page.getByText('Formule de test')).toHaveCount(0);
});

test("un éditeur n'approche pas des formules", async ({ page }) => {
  await staffSignIn(page, DEMO_EDITOR.email, DEMO_EDITOR.password);

  await page.goto('/admin/formules');
  // `requireStaff(['admin'])` renvoie un rôle insuffisant vers son espace.
  await expect(page).not.toHaveURL(/\/admin\/formules/);
  await expect(page.locator('#contenu').getByRole('link', { name: 'Formules' })).toHaveCount(0);
});

/**
 * LA CLÉ DU PRIX STRIPE EST GELÉE dès qu'un prix existe (audit de la PR 21).
 *
 * Le prix Stripe est posé avec la clé secrète : c'est le décor qu'aurait laissé
 * une synchronisation, qu'on ne peut pas jouer ici sans Stripe.
 */
test('une fois un prix Stripe créé, la clé ne se change plus', async ({ page }) => {
  const code = `gel-${Date.now()}`;
  const admin = adminClient();
  await admin.from('plans').insert({
    code,
    name: { fr: 'Formule gelée' },
    amount_cents: 500,
    stripe_lookup_key: `gel_${Date.now()}`,
    stripe_price_id: 'price_decor_test',
    sort_order: 99,
  });

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await page.goto(`/admin/formules?modifier=${code}`);
  const main = page.locator('#contenu');
  await main.getByLabel('Clé du prix Stripe').fill('autre_cle');
  await main.getByRole('button', { name: 'Enregistrer la formule' }).click();

  await expect(page.getByText('La clé du prix Stripe ne peut plus changer')).toBeVisible();
});
