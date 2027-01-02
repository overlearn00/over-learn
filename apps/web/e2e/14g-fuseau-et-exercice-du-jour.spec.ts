import { expect, test, type Page, type Request } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  enterChildMode,
  signUpAndConfirm,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * LE FUSEAU SUIT L'APPAREIL, ET L'EXERCICE DU JOUR SE DIT FAIT (lot 2 de l'audit).
 *
 * La règle est éprouvée en pgTAP (Z1, Z3). Ici : le navigateur la déclenche, elle ne gêne
 * personne, et l'écran relu dit la nouvelle heure.
 */
const PIN = '4821';
// Un niveau qu'aucun autre parcours n'emploie, et ses propres questions.
const LEVEL = '1ere';

async function family(page: Page, firstName: string): Promise<string> {
  const email = uniqueEmail('fuseau');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, firstName, LEVEL);
  await expect(page.getByRole('heading', { name: 'Qui joue ?' })).toBeVisible();
  return (await userIdByEmail(email))!;
}

/** L'appel du fuseau : une action serveur, envoyée à l'adresse de l'écran ouvert. */
const isTimezoneCall = (request: Request) =>
  request.method() === 'POST' &&
  new URL(request.url()).pathname === '/qui-joue' &&
  /^\["(UTC|America\/Guadeloupe)"\]$/.test(request.postData() ?? '');

async function timezoneOf(parent: string): Promise<string> {
  const { data, error } = await adminClient()
    .from('parents')
    .select('timezone')
    .eq('id', parent)
    .single();
  if (error) throw error;
  return data.timezone as string;
}

test.describe('en Guadeloupe', () => {
  test.use({ timezoneId: 'America/Guadeloupe' });

  test("le compte passe à l'heure de l'appareil, et y reste", async ({ page }) => {
    let sent = 0;
    page.on('request', (request) => {
      if (isTimezoneCall(request)) sent += 1;
    });
    const parent = await family(page, 'Maëlle');
    await expect.poll(() => timezoneOf(parent)).toBe('America/Guadeloupe');
    expect(sent).toBe(1);

    // Le fuseau est connu : aucun nouvel appel aux ouvertures suivantes.
    await page.reload({ waitUntil: 'networkidle' });
    expect(sent).toBe(1);
  });

  test("un compte existant se corrige à l'accueil de l'enfant", async ({ page }) => {
    const parent = await family(page, 'Loan');
    await enterChildMode(page, 'Loan');
    const { error } = await adminClient()
      .from('parents')
      .update({ timezone: 'Europe/Paris' })
      .eq('id', parent);
    expect(error).toBeNull();

    await page.goto('/enfant');
    await expect.poll(() => timezoneOf(parent)).toBe('America/Guadeloupe');
  });

  test("un échec n'empêche pas d'entrer", async ({ page }) => {
    const parent = await family(page, 'Théo');
    await expect.poll(() => timezoneOf(parent)).toBe('America/Guadeloupe');
    const { error } = await adminClient()
      .from('parents')
      .update({ timezone: 'Europe/Paris' })
      .eq('id', parent);
    expect(error).toBeNull();

    let refused = 0;
    await page.route('**/qui-joue', async (route) => {
      if (!isTimezoneCall(route.request())) return route.continue();
      refused += 1;
      return route.abort();
    });
    await page.goto('/qui-joue');
    await expect.poll(() => refused).toBeGreaterThan(0);
    await expect(page.getByRole('button', { name: /Théo/ })).toBeVisible();
    await expect(page.locator('.ol-alert--error')).toHaveCount(0);
    expect(await timezoneOf(parent)).toBe('Europe/Paris');

    await page.unroute('**/qui-joue');
    await enterChildMode(page, 'Théo');
  });
});

test.describe('navigateur qui masque son fuseau', () => {
  test.use({ timezoneId: 'UTC' });

  test('le compte garde le sien', async ({ page }) => {
    const answered = page.waitForResponse((response) => isTimezoneCall(response.request()));
    const parent = await family(page, 'Zoé');
    await answered;
    expect(await timezoneOf(parent)).toBe('Europe/Paris');
  });
});

test('toutes les questions réglées, sans « Terminer » : l’exercice du jour est fait', async ({
  page,
}) => {
  const { data: exercise, error } = await adminClient()
    .from('exercises')
    .insert({
      type: 'reformulation',
      subject_code: 'maths',
      level_code: LEVEL,
      status: 'published',
      correct_choice_id: 'a',
      content: {
        fr: {
          prompt: 'La seule question du jour',
          choices: [
            { id: 'a', label: 'La bonne' },
            { id: 'b', label: 'La mauvaise' },
          ],
          explanation: 'Une explication.',
        },
      },
    })
    .select('id')
    .single();
  if (error) throw error;

  try {
    await family(page, 'Nina');
    await enterChildMode(page, 'Nina');
    await expect(page.getByText("Fait aujourd'hui")).toHaveCount(0);

    await page.goto('/enfant/entrainement?matiere=maths');
    await page
      .locator('div.ol-card', { hasText: 'Mathématiques' })
      .getByRole('button', { name: 'Commencer' })
      .click();
    await page.getByRole('radio').first().check();
    await page.getByRole('button', { name: 'Valider ma réponse' }).click();
    // L'écran de la dernière réponse n'a pas changé : l'explication, puis « Terminer ».
    await expect(page.getByText('Bien vu !')).toBeVisible();
    await expect(page.getByText('Terminer', { exact: true })).toBeVisible();

    await page.goto('/enfant');
    await expect(page.getByText("Fait aujourd'hui")).toBeVisible();
  } finally {
    await adminClient().from('exercises').delete().eq('id', exercise.id);
  }
});
