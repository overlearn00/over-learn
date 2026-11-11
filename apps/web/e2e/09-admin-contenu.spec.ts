import { expect, test, type Page } from '@playwright/test';
import { staffSignIn } from './helpers';

/**
 * L'administration du contenu, de bout en bout.
 *
 * Ce qu'elle vérifie, au-delà du fait que « ça marche » :
 *   - un parent sans rôle ne voit pas l'administration ;
 *   - les brouillons apparaissent à l'équipe, et à elle seule ;
 *   - le motif de non-publication est affiché AVANT le clic, et il vient de
 *     la base ;
 *   - un éditeur publie mais n'archive pas ;
 *   - une restauration ramène le contenu sans republier l'élément.
 *
 * CHAQUE TEST CRÉE SON PROPRE CONTENU. La première version de ce fichier
 * s'appuyait sur le jeu de démonstration et le modifiait : le deuxième
 * passage trouvait un brouillon déjà publié et échouait sans que rien ne soit
 * cassé. Un test qui dépend de l'état laissé par le précédent ne prouve plus
 * rien dès qu'un seul d'entre eux tombe.
 *
 * Les comptes, eux, viennent bien du jeu de démonstration :
 * `editeur@overlearn.test` (rôle `editor`), `admin@overlearn.test` (rôle
 * `admin`) et `parent.b@overlearn.test` (aucun rôle).
 */

const EDITOR = 'editeur@overlearn.test';
const ADMIN = 'admin@overlearn.test';
const PARENT = 'parent.b@overlearn.test';

/** « Enregistrer » existe aussi dans le sélecteur de langue de la barre du haut. */
const inMain = (page: Page) => page.locator('#contenu');

function unique(prefix: string): string {
  return `${prefix}-${Date.now()}-${Math.floor(Math.random() * 1e4)}`;
}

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

/**
 * Crée un exercice de reformulation par l'interface et rend l'adresse de sa
 * fiche. Tout passe par les écrans : un décor posé avec la clé secrète ne
 * prouverait pas que le formulaire fonctionne.
 */
async function createExercise(page: Page, prompt: string): Promise<string> {
  await page.goto('/admin/exercices/nouveau');
  await page.getByLabel("Type d'exercice").selectOption('reformulation');
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Consigne').fill(prompt);
  await page.getByLabel('Proposition 1').fill('La bonne');
  await page.getByLabel('Proposition 2').fill('La mauvaise');
  await page.getByLabel('Explication').fill('Parce que la première.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();

  await page.waitForURL(/\/admin\/exercices\/[0-9a-f-]+\?ok=/);
  await expect(page.getByText('Élément créé.')).toBeVisible();

  return new URL(page.url()).pathname;
}

test("un parent sans rôle n'atteint pas l'administration", async ({ page }) => {
  await signInAs(page, PARENT, 'demo-parent-b');

  await page.goto('/admin');

  // Renvoyé vers son propre espace. Lui afficher « accès refusé » lui
  // apprendrait seulement qu'une administration existe.
  //
  // `/bienvenue` est accepté comme `/espace-parent` : un compte dont le
  // consentement n'est plus à jour y est renvoyé une porte plus loin. C'est le
  // cas dès qu'un test a publié de nouvelles mentions légales — ce qui arrive
  // dans la même suite. Ce qu'on vérifie ici n'est pas LAQUELLE des pages
  // parent s'affiche, c'est qu'aucune page d'administration ne s'affiche.
  await expect(page).toHaveURL(/\/(espace-parent|bienvenue)/);
  await expect(page.getByRole('heading', { level: 1, name: 'Administration' })).toBeHidden();
});

test("l'équipe voit ses brouillons", async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  const prompt = unique('Brouillon de test');
  await createExercise(page, prompt);

  await page.goto('/admin');
  await expect(page.getByRole('heading', { level: 1, name: 'Administration' })).toBeVisible();

  // Le tableau de bord compte par statut : c'est la seule question qu'on se
  // pose en arrivant.
  await inMain(page)
    .getByRole('link', { name: /^Brouillon/ })
    .first()
    .click();
  await expect(page).toHaveURL(/\/admin\/exercices\?statut=draft/);

  // Depuis la phase F, la liste est une TABLE : le titre d'une ligne est un
  // en-tête de rangée (`<th scope="row">`), pas un titre de section.
  await expect(page.getByRole('rowheader', { name: prompt })).toBeVisible();
});

test('un exercice de compréhension ne se publie pas avant son texte', async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  // Un texte neuf, laissé en brouillon.
  const slug = unique('texte-brouillon');
  await page.goto('/admin/textes/nouveau');
  await page.getByLabel("Identifiant d'adresse").fill(slug);
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Titre', { exact: true }).fill(slug);
  await page.getByLabel('Texte à lire').fill('Un corps de texte pour le test.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await page.waitForURL(/\/admin\/textes\/[0-9a-f-]+\?ok=/);

  // Un exercice de compréhension rattaché à ce texte en brouillon.
  await page.goto('/admin/exercices/nouveau');
  await page.getByLabel("Type d'exercice").selectOption('comprehension');
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Texte rattaché').selectOption({ label: slug });
  await page.getByLabel('Consigne').fill(unique('Question sur un texte en brouillon'));
  await page.getByLabel('Proposition 1').fill('La bonne');
  await page.getByLabel('Proposition 2').fill('La mauvaise');
  await page.getByLabel('Explication').fill('Parce que la première.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await page.waitForURL(/\/admin\/exercices\/[0-9a-f-]+\?ok=/);

  // Le motif vient de la base, et il est dit AVANT le clic.
  await expect(page.getByText("Non publiable : le texte rattaché n'est pas publié")).toBeVisible();

  // Et le bouton « Publier » est INERTE, avec le motif pour description
  // accessible (recette du 11 novembre 2026, n° 17). Avant, il était offert,
  // le clic partait, et la base répondait OL031 — un aller-retour pour une
  // information déjà affichée trois lignes plus haut.
  //
  // Le bouton grisé n'est pas la règle : `content_publish_check` reste la
  // garde, et c'est elle qui refuserait un formulaire forgé.
  const publier = page.getByRole('button', { name: 'Publier', exact: true });
  await expect(publier).toBeDisabled();
  await expect(publier).toHaveAccessibleDescription(/Non publiable/);
});

test("un éditeur publie, un éditeur n'archive pas", async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  const prompt = unique('Exercice à publier');
  const fiche = await createExercise(page, prompt);

  await expect(page.getByText('Prêt à publier')).toBeVisible();

  await page.getByRole('button', { name: 'Envoyer en relecture' }).click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  await page.getByRole('button', { name: 'Publier', exact: true }).click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  // Publié : l'éditeur peut dépublier, pas archiver. Archiver retire un
  // contenu du produit — plus lourd que le corriger.
  await expect(page.getByRole('button', { name: 'Dépublier' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Archiver' })).toBeHidden();

  // L'administration, elle, archive. On change de compte en vidant les
  // cookies : plus court qu'un parcours de déconnexion, et sans rapport avec
  // ce que ce test cherche à prouver.
  await page.context().clearCookies();
  await signInAs(page, ADMIN, 'demo-admin');

  await page.goto(fiche);
  await expect(page.getByRole('button', { name: 'Archiver' })).toBeVisible();

  await page.getByRole('button', { name: 'Archiver' }).click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  // Archivé, il ne se republie pas d'un coup : il repasse par le brouillon,
  // donc par une relecture.
  await expect(page.getByRole('button', { name: 'Publier', exact: true })).toBeHidden();
  await expect(page.getByRole('button', { name: 'Remettre en brouillon' })).toBeVisible();
});

test('restaurer une version ramène le contenu sans republier', async ({ page }) => {
  await signInAs(page, EDITOR, 'demo-editeur');

  const prompt = unique('Exercice à restaurer');
  const fiche = await createExercise(page, prompt);

  // Une deuxième version, puis une publication, puis une dépublication : on
  // veut prouver que la restauration ne touche pas au statut.
  await page.getByLabel('Consigne').fill(`${prompt} (version 2)`);
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

  await page.getByRole('button', { name: 'Publier', exact: true }).click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();
  await page.getByRole('button', { name: 'Dépublier' }).click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  await page.getByRole('link', { name: 'Historique' }).click();
  await expect(
    page.getByRole('heading', { level: 1, name: 'Historique des modifications' }),
  ).toBeVisible();

  // La version 1 est l'état d'AVANT la deuxième saisie.
  await page
    .locator('div.ol-card', { hasText: 'Version 1' })
    .getByRole('button', { name: 'Restaurer cette version' })
    .click();
  await expect(page.getByText('Version restaurée.')).toBeVisible();

  await page.goto(fiche);
  await expect(page.getByLabel('Consigne')).toHaveValue(prompt);

  // Et le statut n'a pas bougé : toujours dépublié.
  await expect(page.getByRole('button', { name: 'Publier', exact: true })).toBeVisible();
});
