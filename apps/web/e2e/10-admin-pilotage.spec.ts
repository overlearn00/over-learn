import { expect, test, type Page } from '@playwright/test';
import { confirmAction, staffSignIn } from './helpers';

/**
 * Le pilotage par l'administration, de bout en bout.
 *
 * Ce qu'il vérifie, au-delà du fait que « ça marche » :
 *   - une correction de libellé se voit IMMÉDIATEMENT dans l'application, sans
 *     déploiement. C'est la promesse du `CLAUDE.md`, et c'est ici qu'elle se
 *     prouve ou qu'elle tombe ;
 *   - l'ancienne valeur est gardée ;
 *   - un réglage changé depuis l'écran change le comportement du produit ;
 *   - un éditeur ne touche pas aux réglages ni aux textes légaux.
 *
 * Chaque test remet ensuite la valeur d'origine : les autres parcours
 * s'appuient sur les libellés français, et un test qui laisserait
 * « Enregistrer » renommé casserait tous les suivants.
 */

const EDITOR = 'editeur@overlearn.test';
const ADMIN = 'admin@overlearn.test';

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

/** Écrit un texte d'interface par l'écran, et rend la main quand c'est enregistré. */
async function setUiString(page: Page, key: string, value: string): Promise<void> {
  await page.goto(`/admin/textes-interface/${encodeURIComponent(key)}?lang=fr`);
  await inMain(page).getByLabel('Texte affiché').fill(value);
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
}

test("corriger un libellé se voit tout de suite dans l'application", async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  // `welcome.tagline` s'affiche sur la page d'accueil publique.
  await page.goto('/admin/textes-interface?lang=fr&q=welcome.tagline');
  await expect(page.getByText('welcome.tagline')).toBeVisible();

  const original = await (async () => {
    await page.goto('/admin/textes-interface/welcome.tagline?lang=fr');
    return inMain(page).getByLabel('Texte affiché').inputValue();
  })();

  await setUiString(page, 'welcome.tagline', 'Titre corrigé par le test');

  // L'ancienne valeur est gardée : une correction maladroite doit pouvoir se
  // retrouver.
  // `.first()` : chaque exécution des tests ajoute une révision, et l'historique
  // en contient donc plusieurs identiques au bout de quelques passages.
  await expect(page.getByText(`Avant : ${original}`).first()).toBeVisible();

  // Et la page publique le montre, sans déploiement.
  await page.goto('/');
  await expect(
    page.getByRole('heading', { level: 1, name: 'Titre corrigé par le test' }),
  ).toBeVisible();

  // On remet la valeur d'origine : les autres parcours lisent ces libellés.
  await setUiString(page, 'welcome.tagline', original);
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1, name: original })).toBeVisible();
});

test('au-delà de mille textes, aucun ne manque', async ({ page }) => {
  // La base coupe une réponse à mille lignes sans le dire. `site.nav.how` est
  // rangé après la millième : il restait en français sur le site en anglais.
  await page.goto('/');
  await page.context().addCookies([{ name: 'ol_locale', value: 'en', url: page.url() }]);
  await page.goto('/');
  await expect(page.getByText('How it works').first()).toBeVisible();
  await expect(page.getByText('Comment ça marche')).toHaveCount(0);
  await page.context().clearCookies();

  // Et l'écran qui range les textes par page ne l'avait pas non plus.
  await signInAs(page, EDITOR, 'demo-editeur');
  await page.goto('/admin/site');
  await expect(page.getByRole('cell', { name: 'site.nav.how', includeHidden: true })).toHaveCount(
    1,
  );

  // Une virgule dans la recherche n'est pas un séparateur.
  await page.goto(`/admin/textes-interface?lang=fr&q=${encodeURIComponent('français, en')}`);
  await expect(page.getByText('welcome.tagline')).toBeVisible();
});

test('les traductions manquantes se voient, et se remplissent', async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  await page.goto('/admin/textes-interface?lang=en');
  await expect(page.getByRole('heading', { name: 'Traductions manquantes' })).toBeVisible();

  // Le français sert de référence : rien ne peut lui manquer.
  await page.goto('/admin/textes-interface?lang=fr');
  await expect(page.getByRole('heading', { name: 'Traductions manquantes' })).toBeHidden();
});

test("un éditeur n'atteint ni les réglages ni les textes légaux", async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  // Un éditeur corrige des exercices ; il ne décide pas de la durée de
  // conservation des réponses d'un enfant, et il n'engage pas l'entreprise.
  // Renvoyé vers son propre espace — qui le renvoie lui-même à sa mise en
  // route, puisque ce compte de démonstration n'a jamais consenti. Ce qui
  // compte ici : il ne reste pas sur /admin.
  await page.goto('/admin/reglages');
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);

  await page.goto('/admin/mentions');
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);
});

test("un réglage changé à l'écran change le produit", async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/reglages');
  await expect(page.getByRole('heading', { level: 1, name: 'Réglages' })).toBeVisible();

  // Les bornes affichées sont celles que la base applique.
  const card = page.locator('form', {
    has: page.getByRole('heading', { name: 'max_children_per_account' }),
  });
  await expect(card.getByText('Entre 1 et 12')).toBeVisible();

  await card.getByLabel('Texte affiché').fill('3');
  await card.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

  // Hors borne : la base refuse, et le refus est traduit.
  const again = page.locator('form', {
    has: page.getByRole('heading', { name: 'max_children_per_account' }),
  });
  await again.getByLabel('Texte affiché').fill('99');
  await again.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText(/Réessayez/)).toBeVisible();

  // Remise à deux, la valeur du produit : c'est le nombre d'enfants que le
  // site promet, et depuis la recette du 11 novembre 2026 (n° 3) c'est aussi
  // celui que la base applique — il n'y en a plus qu'un.
  const back = page.locator('form', {
    has: page.getByRole('heading', { name: 'max_children_per_account' }),
  });
  await back.getByLabel('Texte affiché').fill('2');
  await back.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
});

test('un réglage vidé est refusé, et sa valeur reste', async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');
  await page.goto('/admin/reglages');

  const field = page
    .locator('form', { has: page.getByRole('heading', { name: 'max_children_per_account' }) })
    .getByLabel('Texte affiché');
  const original = await field.inputValue();

  // Sans le contrôle du navigateur : c'est le serveur qui écrivait zéro.
  await field.fill('');
  await field.evaluate((input) => input.removeAttribute('required'));
  await field.press('Enter');
  await expect(page.getByRole('status')).toContainText('Champ obligatoire');

  await page.goto('/admin/reglages');
  await expect(field).toHaveValue(original);
});

test("l'adresse de contact se règle à l'écran, et la base refuse une fausse", async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');
  await page.goto('/admin/reglages');

  const form = page.locator('form', {
    has: page.getByRole('heading', { name: 'support_email' }),
  });
  const field = form.getByLabel('Adresse électronique');
  const save = form.getByRole('button', { name: 'Enregistrer' });
  const original = await field.inputValue();

  try {
    // `nom@domaine` passe le contrôle du navigateur, pas celui de la base :
    // c'est donc bien elle qui refuse ici.
    await field.fill('nom@domaine');
    await save.click();
    await expect(page.getByText(/Réessayez/)).toBeVisible();
    // Relu sur une page neuve : un champ non rechargé garderait la saisie.
    await page.goto('/admin/reglages');
    await expect(field).toHaveValue(original);

    // Vide est une valeur : « ne rien afficher ».
    await field.fill('');
    await save.click();
    await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
    await expect(field).toHaveValue('');
  } finally {
    await page.goto('/admin/reglages');
    await field.fill(original);
    await save.click();
    await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
  }
});

test('une version de CGU publiée ne se réécrit plus', async ({ page }) => {
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto('/admin/mentions');
  await expect(
    page.getByRole('heading', { level: 1, name: 'Conditions et confidentialité' }),
  ).toBeVisible();

  const version = `cgu-test-${Date.now()}`;
  const form = page.locator('form', { has: page.getByLabel('Version') });
  await form.getByLabel('Version').fill(version);
  await form.getByLabel('Titre', { exact: true }).fill('CGU de test');
  await form.getByLabel('Texte à lire').fill('Un corps de conditions, pour le test.');
  await form.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Élément créé.')).toBeVisible();

  const card = page.locator('div.ol-card', { hasText: version });
  await expect(card.getByText('Pas encore publiée')).toBeVisible();

  // L'avertissement est à côté du bouton, pas en note de bas de page.
  await expect(card.getByText(/Publier est irréversible/)).toBeVisible();

  // Un texte tapé et pas enregistré ne se publie pas : c'est la version
  // enregistrée qui partirait. Le refus garde la saisie.
  const target = `Conditions générales d'utilisation · ${version}`;
  const body = card.getByLabel('Texte à lire');
  await body.fill('Un corps corrigé, pas encore enregistré.');
  await confirmAction(card, 'Publier cette version', target);
  await expect(page.getByRole('status')).toContainText('Enregistrez ou annulez');
  await expect(body).toHaveValue('Un corps corrigé, pas encore enregistré.');
  await expect(card.getByText('Pas encore publiée')).toBeVisible();

  await card.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

  await confirmAction(card, 'Publier cette version', target);
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  // Publiée, elle est figée : plus de formulaire, et le texte le dit.
  const published = page.locator('div.ol-card', { hasText: version });
  await expect(published.getByText(/son texte est figé/)).toBeVisible();
  await expect(published.locator('details.ol-confirm')).toHaveCount(0);
});
