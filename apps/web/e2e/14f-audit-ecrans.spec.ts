import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  enterChildMode,
  openParentSpace,
  signUpAndConfirm,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * LES QUATRE DÉFAUTS D'ÉCRAN DU LOT 2 DE L'AUDIT.
 *
 * Chaque test publie ses propres questions, à un niveau qu'aucun autre parcours
 * n'emploie, et les retire ensuite : il ne dépend d'aucun contenu déjà en base.
 */
const PIN = '4821';
const LEVEL = '2nde';
const SUBJECT = 'maths';
const TEXT_SLUG = 'audit-ecrans';

const made: { table: 'texts' | 'exercises'; id: string }[] = [];

async function publish(table: 'texts' | 'exercises', fields: Record<string, unknown>) {
  const { data, error } = await adminClient()
    .from(table)
    .insert({ subject_code: SUBJECT, level_code: LEVEL, status: 'published', ...fields })
    .select('id')
    .single();
  if (error) throw error;
  made.push({ table, id: data.id });
  return data.id as string;
}

/** Une question dont la première réponse est la bonne. `rank` fixe son ordre. */
function publishQuestion(rank: number, fields: Record<string, unknown> = {}): Promise<string> {
  return publish('exercises', {
    type: 'reformulation',
    created_at: `2000-01-0${rank}T00:00:00Z`,
    correct_choice_id: 'a',
    content: {
      fr: {
        prompt: `Question d'audit numéro ${rank}`,
        choices: [
          { id: 'a', label: 'La bonne' },
          { id: 'b', label: 'La mauvaise' },
          { id: 'c', label: "L'autre mauvaise" },
        ],
        explanation: 'Une explication.',
      },
    },
    ...fields,
  });
}

test.afterEach(async () => {
  for (const { table, id } of made.splice(0).reverse()) {
    const { error } = await adminClient().from(table).delete().eq('id', id);
    expect(error).toBeNull();
  }
  const { error } = await adminClient().from('themes').delete().eq('slug', TEXT_SLUG);
  expect(error).toBeNull();
});

async function freshChild(page: Page, firstName: string): Promise<string> {
  const email = uniqueEmail('audit-ecrans');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, firstName, LEVEL);
  await enterChildMode(page, firstName);

  const { data, error } = await adminClient()
    .from('children')
    .select('id')
    .eq('parent_id', await userIdByEmail(email))
    .single();
  if (error) throw error;
  return data.id as string;
}

/** Ouvre la série de mathématiques et rend son identifiant. */
async function startSeries(page: Page): Promise<string> {
  await page.goto(`/enfant/entrainement?matiere=${SUBJECT}`);
  await page
    .locator('div.ol-card', { hasText: 'Mathématiques' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  return new URL(page.url()).pathname.split('/').pop()!;
}

const validate = (page: Page) => page.getByRole('button', { name: 'Valider ma réponse' });

async function answer(page: Page, rank: number): Promise<void> {
  await page.getByRole('radio').nth(rank).check();
  await validate(page).click();
}

async function attemptsOf(sessionId: string) {
  const { data, error } = await adminClient()
    .from('attempts')
    .select('attempt_no, is_correct, client_elapsed_ms')
    .eq('session_id', sessionId)
    .order('answered_at');
  if (error) throw error;
  return data;
}

async function sessionRow(sessionId: string) {
  const { data, error } = await adminClient()
    .from('attempt_sessions')
    .select('ended_at')
    .eq('id', sessionId)
    .single();
  if (error) throw error;
  return data as { ended_at: string | null };
}

// ===========================================================================
// M1. Un envoi lent n'accepte pas un second envoi.
// ===========================================================================
test("un second clic pendant l'envoi n'enregistre pas un second essai", async ({ page }) => {
  await publishQuestion(1);
  await freshChild(page, 'Awa');
  const session = await startSeries(page);

  // Le réseau lent d'un téléphone : chaque envoi met une seconde et demie.
  let sent = 0;
  await page.route('**/enfant/serie/**', async (route) => {
    if (route.request().method() === 'POST') {
      sent += 1;
      await new Promise((resolve) => setTimeout(resolve, 1500));
    }
    await route.continue();
  });

  await page.getByRole('radio').nth(1).check();
  await validate(page).click();
  await validate(page).click({ force: true });
  await page.keyboard.press('Enter');

  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  // Le temps qu'un second envoi, parti à la suite du premier, arrive en base.
  await page.waitForTimeout(2500);

  expect(await attemptsOf(session)).toHaveLength(1);
  expect(sent).toBe(1);
  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeHidden();

  // La deuxième chance sert vraiment.
  await answer(page, 0);
  await expect(page.getByText('Bien vu !')).toBeVisible();
});

test("pendant l'envoi, le bouton garde le focus et se dit indisponible", async ({ page }) => {
  await publishQuestion(1);
  await freshChild(page, 'Noé');
  await startSeries(page);
  await page.route('**/enfant/serie/**', async (route) => {
    if (route.request().method() === 'POST') {
      await new Promise((resolve) => setTimeout(resolve, 1500));
    }
    await route.continue();
  });

  await page.getByRole('radio').nth(1).check();
  await validate(page).focus();
  await page.keyboard.press('Enter');

  await expect(validate(page)).toHaveAttribute('aria-disabled', 'true');
  await expect(validate(page)).toBeFocused();

  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  await expect(validate(page)).not.toHaveAttribute('aria-disabled');
});

// ===========================================================================
// M3. Le temps passé arrive jusqu'au parent.
// ===========================================================================
test('le temps passé sur chaque essai part avec la réponse, et le parent le lit', async ({
  page,
}) => {
  // L'horloge du NAVIGATEUR seul : le serveur et la base gardent la leur.
  await page.clock.install();
  await publishQuestion(1);
  const child = await freshChild(page, 'Sami');
  const session = await startSeries(page);

  // Valider sans choix ne fait pas repartir le chronomètre : la question est
  // toujours la même, et elle n'a pas quitté l'écran.
  await page.clock.fastForward(60_000);
  await validate(page).click();
  await expect(page.locator('.ol-alert--error')).toBeVisible();
  await page.clock.fastForward(60_000);
  await answer(page, 1);
  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();

  // Après une erreur, il repart : chaque essai porte son propre temps.
  await page.clock.fastForward(30_000);
  await answer(page, 0);
  await expect(page.getByText('Bien vu !')).toBeVisible();

  const [first, second] = await attemptsOf(session);
  expect(first!.client_elapsed_ms).toBeGreaterThanOrEqual(120_000);
  expect(first!.client_elapsed_ms).toBeLessThan(150_000);
  expect(second!.client_elapsed_ms).toBeGreaterThanOrEqual(30_000);
  expect(second!.client_elapsed_ms).toBeLessThan(60_000);

  await openParentSpace(page, `/espace-parent/enfants/${child}/progres`, PIN);
  const minutes = page.locator('div.ol-card', { hasText: 'Minutes passées' });
  await expect(minutes).toBeVisible();
  // Écrit dans la langue de la page : « 2,5 », jamais « 2.5 ».
  await expect(minutes).toHaveText(/Minutes passées\s*2,[5-9]$/);
});

test('relire le texte ne remet pas le chronomètre à zéro', async ({ page }) => {
  await page.clock.install();
  const theme = await adminClient()
    .from('themes')
    .upsert({ slug: TEXT_SLUG, label: { fr: 'Audit' }, status: 'published' });
  if (theme.error) throw theme.error;
  const text = await publish('texts', {
    slug: TEXT_SLUG,
    theme_slug: TEXT_SLUG,
    title: { fr: 'Un texte à relire' },
    body: { fr: 'Un corps de texte.' },
  });
  await publishQuestion(1, { type: 'comprehension', text_id: text });
  await freshChild(page, 'Inès');
  const session = await startSeries(page);

  await page.clock.fastForward(20_000);
  await page.getByRole('link', { name: 'Relire le texte' }).click();
  await expect(page.getByRole('heading', { name: 'Un texte à relire' })).toBeVisible();
  await page.clock.fastForward(60_000);
  await page.getByRole('link', { name: 'Revenir aux questions' }).click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await answer(page, 0);
  await expect(page.getByText('Bien vu !')).toBeVisible();

  const [only] = await attemptsOf(session);
  expect(only!.client_elapsed_ms).toBeGreaterThanOrEqual(80_000);
});

test('sans JavaScript, la réponse part quand même', async ({ page, browser }) => {
  await publishQuestion(1);
  await freshChild(page, 'Lina');
  const session = await startSeries(page);

  const context = await browser.newContext({
    javaScriptEnabled: false,
    storageState: await page.context().storageState(),
  });
  const plain = await context.newPage();
  await plain.goto(page.url());
  await plain.getByRole('radio').first().check();
  await plain.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(plain.getByText('Bien vu !')).toBeVisible();
  await context.close();

  const [only] = await attemptsOf(session);
  expect(only!.is_correct).toBe(true);
  expect(only!.client_elapsed_ms).toBeNull();
});

// ===========================================================================
// M5. Un test de positionnement passé ne se dit pas « aucun test ».
// ===========================================================================
test('le parent lit la date du test passé, tant que le niveau suggéré manque', async ({ page }) => {
  await publishQuestion(1, { type: 'positioning' });
  const child = await freshChild(page, 'Maya');
  const progress = `/espace-parent/enfants/${child}/progres`;

  await openParentSpace(page, progress, PIN);
  await expect(page.getByText('Aucun test de positionnement')).toBeVisible();

  await enterChildMode(page, 'Maya');
  await page.goto('/enfant/entrainement');
  await page.getByRole('button', { name: 'Commencer le test' }).click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  const session = new URL(page.url()).pathname.split('/').pop()!;
  await answer(page, 0);
  await expect(page.getByText('Bien vu !')).toBeVisible();
  await page.getByText('Terminer', { exact: true }).click();
  await page.getByRole('link', { name: 'Faire une autre série' }).click();
  await expect(page).toHaveURL(/\/enfant\/entrainement/);

  // Une date dont le jour change entre Paris et le temps universel : elle
  // s'écrit dans le fuseau de la famille.
  const { error: dated } = await adminClient()
    .from('attempt_sessions')
    .update({ ended_at: '2027-01-14T23:30:00Z', started_at: '2027-01-14T23:20:00Z' })
    .eq('id', session);
  expect(dated).toBeNull();

  await openParentSpace(page, progress, PIN);
  await expect(page.getByText('Test passé le 15 janvier 2027')).toBeVisible();
  await expect(page.getByText('Aucun test de positionnement')).toHaveCount(0);

  // Et la branche « niveau suggéré » passe toujours devant.
  const { error: suggested } = await adminClient()
    .from('attempt_sessions')
    .update({ result: { suggested_level: '3e' } })
    .eq('id', session);
  expect(suggested).toBeNull();
  await page.reload();
  await expect(page.getByText('Niveau suggéré : 3e')).toBeVisible();
  await expect(page.getByText('Test passé le')).toHaveCount(0);
});

test('un test ouvert puis abandonné sans réponse reste « aucun test »', async ({ page }) => {
  await publishQuestion(1, { type: 'positioning' });
  const child = await freshChild(page, 'Ilyes');
  await page.goto('/enfant/entrainement');
  await page.getByRole('button', { name: 'Commencer le test' }).click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  const session = new URL(page.url()).pathname.split('/').pop()!;

  // Ce que l'entretien écrit sur une série laissée en plan.
  const { error } = await adminClient()
    .from('attempt_sessions')
    .update({ ended_at: new Date().toISOString(), result: { abandoned: true } })
    .eq('id', session);
  expect(error).toBeNull();

  await openParentSpace(page, `/espace-parent/enfants/${child}/progres`, PIN);
  await expect(page.getByText('Aucun test de positionnement')).toBeVisible();
  await expect(page.getByText('Test passé le')).toHaveCount(0);
});

// ===========================================================================
// M6. Quitter l'écran de fin ferme la série.
// ===========================================================================
for (const [label, destination] of [
  ["Retour à l'accueil", /\/enfant$/],
  ['Faire une autre série', /\/enfant\/entrainement/],
] as const) {
  test(`« ${label} » ferme la série avant de quitter l'écran de fin`, async ({ page }) => {
    await publishQuestion(1);
    await freshChild(page, 'Yanis');
    const session = await startSeries(page);
    await answer(page, 0);
    await expect(page.getByText('Bien vu !')).toBeVisible();

    // L'écran de fin d'une série encore OUVERTE : la page rouverte par son adresse.
    await page.goto(`/enfant/serie/${session}`);
    await expect(page.getByRole('heading', { name: 'Série terminée' })).toBeVisible();
    expect((await sessionRow(session)).ended_at).toBeNull();

    // Un seul corail : « Retour à l'accueil » garde l'apparence secondaire.
    const coral = page.locator('.ol-button--accent');
    await expect(coral).toHaveCount(1);
    await expect(coral).toHaveText('Faire une autre série');

    await page.locator('#contenu .ol-button', { hasText: label }).click();
    await expect(page).toHaveURL(destination);
    expect((await sessionRow(session)).ended_at).not.toBeNull();

    await page.goto('/enfant');
    await expect(page.getByText('Fait aujourd')).toBeVisible();
  });
}

test("quitter l'écran de fin par un onglet ne laisse pas la série ouverte", async ({ page }) => {
  await publishQuestion(1);
  await freshChild(page, 'Aya');
  const session = await startSeries(page);
  await answer(page, 0);
  await expect(page.getByText('Bien vu !')).toBeVisible();
  await page.getByText('Terminer', { exact: true }).click();
  await expect(page.getByRole('heading', { name: 'Série terminée' })).toBeVisible();

  await page.getByRole('navigation').getByRole('link', { name: 'Accueil' }).click();
  await expect(page).toHaveURL(/\/enfant$/);
  await expect(page.getByText('Fait aujourd')).toBeVisible();
  expect((await sessionRow(session)).ended_at).not.toBeNull();
});
