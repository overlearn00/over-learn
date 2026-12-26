import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
} from './helpers';

/**
 * LES CORRECTIONS DE LA RECETTE DU 11 NOVEMBRE 2026.
 *
 * Chaque test tient à un défaut relevé pendant la recette manuelle, et le
 * numéro cité est celui du rapport (`docs/recette-manuelle-2026-11-11.md`).
 * Ce fichier existe pour qu'aucun d'eux ne revienne en silence.
 *
 * Les comptes viennent du jeu de démonstration, comme ailleurs.
 *
 * POURQUOI « 14d » ET NON « 18 ». Playwright joue les fichiers dans l'ordre
 * alphabétique, et `15-contenu-demo.spec.ts` EFFACE le contenu de
 * démonstration — le sien dit d'ailleurs qu'il doit tourner en dernier.
 * Nommé « 18 », ce fichier passait après lui : le niveau 4e n'avait plus un
 * seul exercice publié, et la carte « Commencer » n'apparaissait jamais.
 */

const EDITOR = 'editeur@overlearn.test';

/** « Enregistrer » existe aussi dans le sélecteur de langue de la barre du haut. */
const inMain = (page: Page) => page.locator('#contenu');

function unique(prefix: string): string {
  return `${prefix}-${Date.now()}-${Math.floor(Math.random() * 1e4)}`;
}

test('n° 4 — un exercice refusé garde la consigne déjà tapée', async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  // Une consigne longue, et UNE seule proposition : l'action refuse.
  const prompt = unique('Une consigne qu’on ne veut surtout pas retaper');

  await page.goto('/admin/exercices/nouveau');
  await page.getByLabel("Type d'exercice").selectOption('reformulation');
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Consigne').fill(prompt);
  await page.getByLabel('Proposition 1').fill('La seule');
  await page.getByLabel('Explication').fill('Une explication, elle aussi tapée.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();

  await expect(page.getByText('Il faut au moins deux propositions.')).toBeVisible();

  // CE QUI COMPTE : la page n'a pas été reconstruite depuis la base. Tout ce
  // qui a été tapé est encore là, listes déroulantes comprises — sans quoi un
  // exercice de CE2 repartirait au premier niveau de la liste.
  await expect(page.getByLabel('Consigne')).toHaveValue(prompt);
  await expect(page.getByLabel('Proposition 1')).toHaveValue('La seule');
  await expect(page.getByLabel('Explication')).toHaveValue('Une explication, elle aussi tapée.');
  await expect(page.getByLabel('Niveau', { exact: true })).toHaveValue('ce2');

  // Le défaut corrigé suffit : on complète et on enregistre pour de bon.
  await page.getByLabel('Proposition 2').fill('La mauvaise');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await page.waitForURL(/\/admin\/exercices\/[0-9a-f-]+\?ok=/);
});

test('une proposition vide au milieu ne déplace pas la bonne réponse', async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  await page.goto('/admin/exercices/nouveau');
  await page.getByLabel("Type d'exercice").selectOption('reformulation');
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Consigne').fill(unique('Un trou au milieu'));
  await page.getByLabel('Proposition 1').fill('Première');
  await page.getByLabel('Proposition 3').fill('Troisième');
  await page.getByLabel('Proposition 4').fill('La bonne');
  await page.locator('select[name="correct"]').selectOption('d');
  await page.getByLabel('Explication').fill('Une explication.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await page.waitForURL(/\/admin\/exercices\/[0-9a-f-]+\?ok=/);

  // Relu depuis la base : les propositions sont remontées d'un rang, et la
  // bonne réponse les a suivies.
  await expect(page.getByLabel('Proposition 3')).toHaveValue('La bonne');
  await expect(page.locator('select[name="correct"]')).toHaveValue('c');

  // Jamais publié ni tenté : son type se corrige encore, et s'enregistre.
  await page.getByLabel("Type d'exercice").selectOption('positioning');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
  await page.reload();
  await expect(page.getByLabel("Type d'exercice")).toHaveValue('positioning');
});

test("n° 5 — l'adresse d'un texte se corrige en brouillon, et se fige publiée", async ({
  page,
}) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  const slug = unique('texte-adresse');

  await page.goto('/admin/textes/nouveau');
  await page.getByLabel("Identifiant d'adresse").fill(slug);
  await page.getByLabel('Matière', { exact: true }).selectOption('francais');
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  // Un thème PUBLIÉ, choisi explicitement : la garde de publication refuse un
  // texte dont le thème est encore en brouillon, et d'autres tests en créent.
  await page.getByLabel('Thème', { exact: true }).selectOption('vie-quotidienne');
  await page.getByLabel('Titre', { exact: true }).fill(slug);
  await page.getByLabel('Texte à lire').fill('Un corps de texte pour le test.');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await page.waitForURL(/\/admin\/textes\/[0-9a-f-]+\?ok=/);

  // EN BROUILLON : le champ existe, et la correction prend. Personne n'a
  // encore lu ce texte, donc aucun lien partagé ne casse.
  const corrected = `${slug}-corrige`;
  await expect(page.getByLabel("Identifiant d'adresse")).toHaveValue(slug);
  await page.getByLabel("Identifiant d'adresse").fill(corrected);
  // Le niveau aussi se corrige, ce qui était impossible avant.
  await page.getByLabel('Niveau', { exact: true }).selectOption('cm1');
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();

  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();
  await expect(page.getByLabel("Identifiant d'adresse")).toHaveValue(corrected);
  await expect(page.getByLabel('Niveau', { exact: true })).toHaveValue('cm1');

  // UNE FOIS PUBLIÉ : le champ disparaît. L'adresse est publique, elle a pu
  // être partagée, et la changer casserait les liens.
  await page.getByRole('button', { name: 'Publier', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Dépublier' })).toBeVisible();
  await expect(page.getByLabel("Identifiant d'adresse")).toBeHidden();

  // Le rangement, lui, reste corrigeable : il ne tient dans aucune adresse.
  await expect(page.getByLabel('Niveau', { exact: true })).toBeVisible();
});

test("n° 6 — l'export d'une leçon porte les colonnes des leçons", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  // `/admin/export/lesson` servait des lignes d'exercices sous l'en-tête des
  // leçons : un tableau dont chaque cellule était sous la mauvaise colonne, et
  // qu'aucun message n'annonçait.
  const response = await page.request.get('/admin/export/lesson');
  expect(response.ok()).toBe(true);

  const csv = await response.text();
  const header = csv.split('\n')[0] ?? '';

  expect(header).toContain('section_heading_fr');
  expect(header).toContain('summary_fr');
  // Les colonnes d'un exercice n'ont rien à faire dans ce fichier.
  expect(header).not.toContain('prompt_fr');
});

test("n° 19 — arrêter une série en cours montre l'écran de fin", async ({ page }) => {
  const email = uniqueEmail('abandon');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '4821');
  await addFirstChild(page, 'Lina', '4e');

  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Lina/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Lina' })).toBeVisible();

  await page.getByRole('link', { name: 'Exercices' }).click();
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();

  await expect(page.getByText('Question 1 sur')).toBeVisible();

  // Une question répondue, puis on s'arrête au milieu. « Terminer » menait
  // droit à « Mes progrès » : l'enfant avait travaillé, et rien ne le lui
  // disait.
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await page.getByRole('link', { name: 'Question suivante' }).click();

  await expect(page.getByText('Question 2 sur')).toBeVisible();
  await page.getByRole('button', { name: 'Terminer' }).click();

  // Le même écran de fin qu'une série menée au bout, et un score qui ne
  // compte que ce qui a été répondu.
  await expect(page.getByRole('heading', { name: 'Série terminée' })).toBeVisible();
  await expect(page.getByText(/Tu as réussi 1 question/)).toBeVisible();
});
