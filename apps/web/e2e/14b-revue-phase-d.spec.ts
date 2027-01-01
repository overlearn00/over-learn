import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  DEMO_ADMIN,
  enterChildMode,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
} from './helpers';

/**
 * LES CORRECTIONS DE LA REVUE DE LA PHASE D.
 *
 * Ce fichier porte un « b » pour tourner AVANT `15-contenu-demo`, qui efface le
 * contenu de démonstration : les parcours ci-dessous ont besoin du texte
 * « Les courses de la semaine » et de ses deux exercices de 4e.
 *
 * Chaque test vise un défaut relevé sur le site en ligne, et vérifie ce qui ne
 * se voit PAS sur une capture d'écran : un comptage qui mentait, un lien qui
 * manquait, un arrêt de tabulation par mot.
 */

/** Le nombre écrit dans un libellé « Publié : 3 ». */
function countIn(text: string): number {
  const match = /(\d+)/.exec(text);
  return match ? Number(match[1]) : Number.NaN;
}

async function freshChild(page: Page, firstName: string): Promise<void> {
  await signUpAndConfirm(page, uniqueEmail('revue-d'));
  await acceptConsent(page);
  await createPin(page, '4821');
  await addFirstChild(page, firstName, '4e');
  await enterChildMode(page, firstName);
}

/** Ouvre la série de français du jeu de démonstration (deux questions). */
async function startFrenchSeries(page: Page): Promise<void> {
  await page.goto('/enfant/entrainement?matiere=francais');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
}

/** Répond juste : la bonne réponse du jeu de démonstration est toujours la première. */
async function answerCorrectly(page: Page): Promise<void> {
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
}

// ===========================================================================
// 1. Le tableau de bord ne mentait plus sur ses comptes.
// ===========================================================================
/**
 * LE DÉFAUT : « Exercices par statut » affichait 0 partout alors que
 * `/admin/exercices` listait quatre exercices. La cause était un `select('*')`
 * sur une table dont une colonne (`correct_choice_id`) n'est pas lisible par
 * un client : Postgres refusait la requête entière, et le `?? 0` transformait
 * le refus en « aucun exercice ».
 *
 * Ce test ne vérifie pas un chiffre écrit à l'avance — il changerait au premier
 * exercice ajouté par un autre parcours. Il vérifie que les DEUX écrans disent
 * la même chose, ce qui est exactement la promesse rompue.
 */
test('le tableau de bord compte ce que la liste montre', async ({ page }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  for (const [status, label] of [
    ['published', 'Publié'],
    ['draft', 'Brouillon'],
  ] as const) {
    await page.goto(`/admin/exercices?statut=${status}`);
    const listed = await page.locator('#contenu').getByRole('link', { name: 'Modifier' }).count();

    await page.goto('/admin');
    const card = page.locator('div.ol-card').filter({ hasText: 'Exercices par statut' });
    const line = await card.getByRole('link', { name: new RegExp(`^${label}`) }).innerText();

    // Un comptage refusé s'affiche maintenant comme tel : si cette chaîne
    // apparaît, le privilège de colonne a encore mordu quelque part.
    expect(line).not.toContain('indisponible');
    expect(countIn(line)).toBe(listed);
  }
});

// ===========================================================================
// 2 et 3. La question de compréhension, son texte et sa bonne réponse.
// ===========================================================================
/**
 * LE DÉFAUT : l'exercice du jour s'ouvre sur une MATIÈRE, pas sur un texte. La
 * question « Pourquoi Lina hésite-t-elle au rayon fruits ? » arrivait donc sans
 * le passage — posée à quelqu'un qui n'a jamais vu Lina.
 */
test('une question de compréhension propose de relire son texte, et y ramène', async ({ page }) => {
  await freshChild(page, 'Lina');
  await startFrenchSeries(page);

  // Question 1 : une reformulation, sans texte source. Aucun lien à proposer.
  await expect(page.getByRole('link', { name: 'Relire le texte' })).toHaveCount(0);

  await answerCorrectly(page);
  await page.getByRole('link', { name: 'Question suivante' }).click();
  await expect(page.getByText('Question 2 sur')).toBeVisible();
  await expect(page.getByText('rayon fruits')).toBeVisible();

  // Question 2 : rattachée au texte, donc le lien est là.
  await page.getByRole('link', { name: 'Relire le texte' }).click();

  await expect(page.getByRole('heading', { name: 'Les courses de la semaine' })).toBeVisible();

  // Et l'action principale RAMÈNE à la question, elle n'en ouvre pas une autre.
  await page.getByRole('link', { name: 'Revenir aux questions' }).click();
  await expect(page.getByText('Question 2 sur')).toBeVisible();
  await expect(page.getByText('rayon fruits')).toBeVisible();
});

/**
 * LE DÉFAUT : le panneau de retour disait « Pas tout à fait… » puis expliquait,
 * sans jamais dire QUELLE était la bonne réponse. Un élève qui s'est trompé
 * deux fois repartait avec une explication et sans la réponse.
 */
test('le panneau de retour dit la bonne réponse, avant le pourquoi', async ({ page }) => {
  await freshChild(page, 'Sami');
  await startFrenchSeries(page);

  // Deux essais ratés : la question est réglée, donc la réponse se dit.
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();

  // Tant qu'un essai reste, la base ne rend pas la réponse : rien ne s'affiche.
  await expect(page.getByText('La bonne réponse')).toHaveCount(0);

  await page.getByRole('radio').nth(2).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  const panel = page.locator('.ol-feedback');
  const reveal = panel.locator('.ol-answer-reveal');
  await expect(reveal).toBeVisible();
  await expect(reveal).toContainText('La bonne réponse');
  await expect(reveal).toContainText('deux idées qui se contredisent');
  await expect(panel.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
});

// ===========================================================================
// 4 et 5d. La fin de série est un moment de récompense, et l'accueil le sait.
// ===========================================================================
test('la fin de série récompense, et l accueil affiche la série du jour comme faite', async ({
  page,
}) => {
  await freshChild(page, 'Awa');
  await startFrenchSeries(page);

  await answerCorrectly(page);
  await page.getByRole('link', { name: 'Question suivante' }).click();
  await answerCorrectly(page);
  await page.getByRole('button', { name: 'Terminer' }).click();

  await expect(page.getByRole('heading', { name: 'Série terminée' })).toBeVisible();

  const reward = page.locator('.ol-reward');
  // L'avatar est là : c'est le même compagnon que sur l'accueil.
  await expect(reward.locator('.ol-avatar')).toBeVisible();
  // Le score est dit positivement, et sans pourcentage.
  await expect(reward.getByText('Tu as réussi 2 questions sur 2')).toBeVisible();
  // Le badge « Premier pas » tombe à la première bonne réponse : il est donc
  // gagné PENDANT cette série, et l'écran le montre.
  await expect(reward.getByText('Premier pas')).toBeVisible();

  await expect(page.getByRole('link', { name: 'Retour à l' })).toBeVisible();

  // « Terminer » a fermé la série : l'étape suivante n'est plus qu'un lien. La
  // série encore ouverte sur cet écran est éprouvée dans `14f-audit-ecrans`.
  await page.getByRole('link', { name: 'Faire une autre série' }).click();
  await expect(page).toHaveURL(/\/enfant\/entrainement/);

  await page.goto('/enfant');
  await expect(page.getByText('Fait aujourd')).toBeVisible();
  // Même libellé que l'écran de fin : « Recommencer » laissait croire qu'on
  // refaisait la même série.
  await expect(page.getByRole('button', { name: 'Faire une autre série' })).toBeVisible();
});

// ===========================================================================
// 5a, 5b, 5c. L'accueil de l'élève.
// ===========================================================================
test("l'accueil salue une fois, et montre l'exercice du jour avant l'avatar", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await freshChild(page, 'Lina');

  // Une seule salutation : « Bonjour » puis « Salut Lina » disaient deux fois
  // la même chose, à deux tailles.
  await expect(page.getByRole('heading', { level: 1, name: 'Salut Lina' })).toBeVisible();
  await expect(page.getByText('Bonjour', { exact: true })).toHaveCount(0);

  // Sur un téléphone, l'exercice du jour ouvre l'écran : c'est la seule chose
  // que l'élève vient faire, et il arrivait après l'avatar, la série, l'aide et
  // les badges.
  const daily = await page.locator('.ol-outline-card').first().boundingBox();
  const rail = await page.locator('.ol-child-rail').boundingBox();
  expect(daily?.y ?? 0).toBeLessThan(rail?.y ?? 0);

  // La carte des badges ne dit plus « À gagner » sur un badge gagné.
  await expect(page.getByRole('link', { name: 'Voir tous mes badges' })).toBeVisible();
});

test('les badges gagnés passent devant, sur la carte de l accueil', async ({ page }) => {
  await freshChild(page, 'Noé');
  await startFrenchSeries(page);
  await answerCorrectly(page);

  // On ATTEND le panneau de retour avant de quitter la page : `click` rend la
  // main dès que le clic est posé, pas quand la tentative est écrite. Sans
  // cette attente, l'accueil est demandé pendant que la base enregistre, et le
  // badge n'est pas encore tombé.
  await expect(page.locator('.ol-feedback')).toBeVisible();

  await page.goto('/enfant');
  const rail = page.locator('.ol-badge-rail');
  const first = rail.locator('.ol-badge-chip').first();

  await expect(first).toHaveClass(/ol-badge-chip--earned/);
  await expect(first).toContainText('Premier pas');
  await expect(first).toContainText('Gagné');
});

// ===========================================================================
// 6c. Le texte est UN arrêt de tabulation.
// ===========================================================================
/**
 * LE DÉFAUT : chaque mot était un arrêt de tabulation. Une page de cent
 * cinquante mots demandait cent cinquante Tab pour atteindre le bouton
 * d'action : au clavier, l'écran était inutilisable.
 */
test('le texte à lire est un seul arrêt de tabulation', async ({ page }) => {
  await freshChild(page, 'Lina');

  await page.goto('/enfant/lire/texte/courses-budget-demo');
  await expect(page.getByRole('heading', { name: 'Les courses de la semaine' })).toBeVisible();

  const words = page.locator('.ol-word');
  expect(await words.count()).toBeGreaterThan(30);
  // Un seul mot est atteignable par Tab ; les autres sont hors parcours.
  await expect(page.locator('.ol-word[tabindex="0"]')).toHaveCount(1);

  // Les flèches déplacent le focus d'un mot à l'autre.
  await words.first().focus();
  await page.keyboard.press('ArrowRight');
  await expect(words.nth(1)).toBeFocused();
  await page.keyboard.press('ArrowLeft');
  await expect(words.first()).toBeFocused();

  // « Écouter » n'est plus un aplat corail : un seul accent par écran, et c'est
  // « Passer aux questions ».
  const listen = page.getByRole('button', { name: 'Écouter' });
  await expect(listen).toBeVisible();
  await expect(listen).not.toHaveClass(/ol-toolbar__button--accent/);
});

// ===========================================================================
// 11, 12, 13. Filtres nommés, numéros appelables, menu de profil.
// ===========================================================================
test('les deux rangées de filtres des cours sont nommées et montrent leur choix', async ({
  page,
}) => {
  await freshChild(page, 'Lina');

  await page.goto('/enfant/lire');
  await expect(page.getByRole('heading', { name: 'Type', exact: true })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Matière', exact: true })).toBeVisible();

  await page
    .getByRole('navigation', { name: 'Type' })
    .getByRole('link', { name: 'Textes' })
    .click();

  const chosen = page
    .getByRole('navigation', { name: 'Type' })
    .getByRole('link', { name: 'Textes' });
  await expect(chosen).toHaveAttribute('aria-current', 'page');
});

test("les numéros d'aide sont des liens appelables", async ({ page }) => {
  await freshChild(page, 'Sami');

  await page.goto('/enfant/aide');
  await expect(page.getByRole('link', { name: /119/ })).toHaveAttribute('href', 'tel:119');
  await expect(page.getByRole('link', { name: /3114/ })).toHaveAttribute('href', 'tel:3114');
  await expect(page.getByRole('link', { name: /^15/ })).toHaveAttribute('href', 'tel:15');
});

test('le déclencheur du menu de profil est un vrai bouton', async ({ page }) => {
  await freshChild(page, 'Lina');

  const trigger = page.getByRole('button', { name: 'Lina' });
  await expect(trigger).toBeVisible();
  await expect(trigger).toHaveAttribute('aria-expanded', 'false');

  await trigger.click();
  await expect(trigger).toHaveAttribute('aria-expanded', 'true');
  await expect(page.getByRole('button', { name: 'Sortir du mode enfant' })).toBeVisible();

  // Échap referme : un menu qu'on ne peut fermer qu'à la souris n'est pas
  // utilisable au clavier.
  await page.keyboard.press('Escape');
  await expect(trigger).toHaveAttribute('aria-expanded', 'false');
});

// ===========================================================================
// 7. La typographie française arrive jusqu'à l'écran.
// ===========================================================================
/**
 * Les tests unitaires de `frenchTypography` vivent dans `00-typographie.spec.ts`.
 * Celui-ci vérifie l'autre moitié : que la fonction est bien BRANCHÉE, sur le
 * contenu stocké comme sur les textes d'interface.
 */
test('les espaces fines insécables arrivent jusqu au texte lu', async ({ page }) => {
  await freshChild(page, 'Lina');
  await startFrenchSeries(page);
  await answerCorrectly(page);
  await page.getByRole('link', { name: 'Question suivante' }).click();

  // La consigne vient de `exercises.content`, en base, avec une espace
  // ordinaire. À l'écran, c'est une fine insécable.
  const prompt = await page.locator('.ol-question').innerText();
  expect(prompt).toContain(' ?');

  // Un libellé d'interface suit la même règle.
  await page.goto('/enfant/aide');
  const title = await page.getByRole('heading', { level: 1 }).innerText();
  expect(title).toContain(' ?');
});

// ===========================================================================
// Finitions : le pluriel arrive jusqu'à l'écran.
// ===========================================================================
/**
 * « Tu as réussi 1 questions sur 2 » : le défaut relevé au contrôle de la phase
 * D. Les tests unitaires de `formatMessage` vivent dans `00-pluriels.spec.ts` ;
 * celui-ci vérifie que la forme plurielle stockée en base est bien résolue sur
 * l'écran de fin.
 */
test("l'écran de fin accorde le score au singulier", async ({ page }) => {
  await freshChild(page, 'Inès');
  await startFrenchSeries(page);

  // Q1 : ratée deux fois. Q2 : juste. Une seule question réussie.
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Il te reste 1 essai.')).toBeVisible();
  await page.getByRole('radio').nth(2).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await page.getByRole('link', { name: 'Question suivante' }).click();
  await answerCorrectly(page);
  await page.getByRole('button', { name: 'Terminer' }).click();

  await expect(
    page.locator('.ol-reward').getByText('Tu as réussi 1 question sur 2.'),
  ).toBeVisible();
  // Et l'avatar ne répète plus le titre : il a sa propre phrase.
  await expect(page.locator('.ol-reward').getByText('Série terminée')).toHaveCount(0);
});
