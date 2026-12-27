import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  confirmAction,
  createPin,
  DEMO_ADMIN,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
  unlockWithPin,
} from './helpers';

/**
 * RIEN NE DÉBORDE À 320 PX.
 *
 * 320 px, c'est un iPhone SE de première génération, et surtout le PLANCHER
 * que le plan design v2 fixe pour la phase G. Ce n'est pas une coquetterie :
 * un enfant qui travaille sur le vieux téléphone de la maison est exactement
 * celui pour qui ce produit existe.
 *
 * CE QUI EST VÉRIFIÉ, et pourquoi c'est ce chiffre-là : `scrollWidth` du
 * document contre son `clientWidth`. Si le premier dépasse, la PAGE ENTIÈRE
 * défile de côté — barre du haut comprise — et on perd le fil d'une ligne à
 * l'autre. Une zone qui défile pour elle-même (une table d'administration, la
 * bande de navigation) ne compte pas : elle est bornée par son conteneur, et
 * `scrollWidth` du document ne la voit pas.
 *
 * Ce défaut a été trouvé à la phase F et corrigé : `.ol-page` est un élément de
 * grille, et `margin-inline: auto` annule son étirement — il reprenait alors la
 * largeur de son contenu, donc celle de la plus large des tables. Ce test
 * existe pour que cela ne revienne pas sans qu'on le sache.
 *
 * Une marge d'un pixel est tolérée : les navigateurs arrondissent les largeurs
 * fractionnaires, et un écart de 0,5 px arrondi au-dessus n'est pas un
 * débordement.
 */

const WIDTH = 320;
const PIN = '4815';
const CHILD = 'Lina';
const LEVEL = '4e';

test.use({ viewport: { width: WIDTH, height: 720 } });

async function expectNoSideScroll(page: Page, where: string): Promise<void> {
  const overflow = await page.evaluate(() => {
    const root = document.documentElement;
    // L'élément le plus large qui dépasse : sans son nom, l'échec dit « ça
    // déborde » et laisse chercher.
    let culprit = '';
    let widest = 0;
    for (const element of Array.from(document.body.querySelectorAll('*'))) {
      const box = element.getBoundingClientRect();
      if (box.right > widest) {
        widest = box.right;
        culprit = `${element.tagName.toLowerCase()}.${(element.className || '').toString().split(' ').filter(Boolean).join('.')}`;
      }
    }
    return { scroll: root.scrollWidth, client: root.clientWidth, culprit };
  });

  expect(
    overflow.scroll,
    `${where} déborde à ${WIDTH} px (${overflow.scroll} px) — élément le plus large : ${overflow.culprit}`,
  ).toBeLessThanOrEqual(overflow.client + 1);
}

test('les écrans publics tiennent dans 320 px', async ({ page }) => {
  for (const path of [
    '/',
    '/etablissements',
    '/demo',
    '/connexion',
    '/inscription',
    '/mot-de-passe-oublie',
    '/mentions/cgu',
    '/suppression-compte',
  ]) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expectNoSideScroll(page, path);
  }
});

test('une longue adresse de contact se coupe au lieu de déborder', async ({ page }) => {
  const service = adminClient();
  const { data } = await service
    .from('app_settings')
    .select('value')
    .eq('key', 'support_email')
    .single();
  const original = String(data?.value ?? '');
  const long = 'une-adresse-de-contact-vraiment-tres-longue@un-domaine-tres-long.overlearn.test';

  try {
    const { error } = await service
      .from('app_settings')
      .update({ value: long })
      .eq('key', 'support_email');
    expect(error).toBeNull();

    await page.goto('/suppression-compte');
    await expect(page.getByRole('link', { name: long })).toBeVisible();
    await expectNoSideScroll(page, '/suppression-compte');
  } finally {
    await service.from('app_settings').update({ value: original }).eq('key', 'support_email');
  }
});

test("les écrans d'une famille tiennent dans 320 px", async ({ page }) => {
  const email = uniqueEmail('largeur320');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, LEVEL);

  await page.goto('/qui-joue');
  await expectNoSideScroll(page, '/qui-joue');

  await page.getByRole('button', { name: new RegExp(CHILD) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();

  for (const path of [
    '/enfant',
    '/enfant/entrainement',
    '/enfant/progres',
    '/enfant/badges',
    '/enfant/avatar',
    '/enfant/reglages',
    '/enfant/aide',
  ]) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expectNoSideScroll(page, path);
  }

  await page.goto('/espace-parent');
  await unlockWithPin(page, PIN);
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();

  for (const path of [
    '/espace-parent',
    '/espace-parent/enfants',
    '/espace-parent/abonnement',
    '/espace-parent/messages',
    '/espace-parent/reglages',
  ]) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expectNoSideScroll(page, path);
  }
});

test("les écrans d'administration tiennent dans 320 px", async ({ page }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  // Les écrans de l'équipe sont ceux qui portent les TABLES : c'est là que le
  // débordement est arrivé, et c'est là qu'il reviendrait.
  for (const path of [
    '/admin',
    '/admin/exercices',
    '/admin/textes',
    '/admin/lecons',
    '/admin/medias',
    '/admin/site',
    '/admin/faq',
    '/admin/matieres',
    '/admin/themes',
    '/admin/badges',
    '/admin/avatar',
    '/admin/textes-interface',
    '/admin/journal',
    '/admin/equipe',
    '/admin/reglages',
    '/admin/formules',
  ]) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expectNoSideScroll(page, path);
  }
});

test('la confirmation ouverte dans une rangée de table se lit à 320 px', async ({ page }) => {
  // Une question longue, dans la table qui a le plus de boutons par rangée.
  const question = `Que se passe-t-il quand une question vraiment très longue doit être supprimée ? ${Date.now()}`;
  const { error } = await adminClient()
    .from('faq_items')
    .insert({ question: { fr: question }, answer: { fr: 'Réponse' }, sort_order: 9000 });
  expect(error).toBeNull();

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await page.goto('/admin/faq');

  const row = page.getByRole('row').filter({ hasText: question });
  await row.locator('details.ol-confirm > summary').click();
  const panel = row.locator('.ol-confirm__panel');
  await expect(panel).toBeVisible();
  await panel.scrollIntoViewIfNeeded();

  // Le panneau entier tient dans la partie visible de la table : on le lit sans
  // défiler de côté à chaque ligne. Et il ne se réduit pas à la largeur du bouton.
  const { width, visible } = await panel.evaluate((element) => ({
    width: element.getBoundingClientRect().width,
    visible: element.closest('.ol-table-wrap')?.clientWidth ?? 0,
  }));
  expect(width).toBeLessThanOrEqual(visible);
  expect(width).toBeGreaterThan(200);
  await expectNoSideScroll(page, '/admin/faq, confirmation ouverte');

  await row.locator('details.ol-confirm > summary').click();
  await confirmAction(row, 'Supprimer', question);
  await expect(page.getByText('Élément supprimé.')).toBeVisible();
});
