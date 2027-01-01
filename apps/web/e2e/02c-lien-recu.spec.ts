import { expect, test, type Browser, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  enterChildMode,
  enrollSecondFactor,
  grantStaffRole,
  parentClient,
  signUpAndConfirm,
  STRONG_PASSWORD,
  submitCode,
  uniqueEmail,
  waitForEmailLink,
} from './helpers';

/**
 * UN LIEN REÇU N'OUVRE PAS UN COMPTE SANS LE DIRE (ADR 0096).
 *
 * Un lien vérifié dit quel compte il ouvre, pas que la personne qui le suit en
 * est la propriétaire. L'écran montre donc l'adresse avant de poser ou de
 * remplacer une session, et « Annuler » laisse l'appareil comme il était.
 */

const PIN = '7391';
const NEW_PASSWORD = 'mot-de-passe-choisi-ensuite-2';
const SESSION = /^sb-.+-auth-token(\.\d+)?$/;
const CONFIRM = /\/auth\/confirmer$/;

async function family(page: Page, prefix: string, child: string): Promise<string> {
  const email = uniqueEmail(prefix);
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, child, 'ce2');
  return email;
}

async function account(prefix: string): Promise<string> {
  const email = uniqueEmail(prefix);
  const { error } = await adminClient().auth.admin.createUser({
    email,
    password: STRONG_PASSWORD,
    email_confirm: true,
  });
  expect(error).toBeNull();
  return email;
}

/** Un compte confirmé, et le lien de réinitialisation que reçoit sa boîte. */
async function accountWithLink(prefix: string): Promise<{ email: string; link: string }> {
  const email = await account(prefix);
  return { email, link: await recoveryLink(email) };
}

async function recoveryLink(email: string): Promise<string> {
  const { error } = await adminClient().auth.resetPasswordForEmail(email);
  expect(error).toBeNull();
  return waitForEmailLink(email);
}

/** La session d'origine marche encore : l'enfant qui jouait retrouve son écran. */
async function expectOpenAccount(page: Page, child: string): Promise<void> {
  await page.goto('/enfant');
  await expect(page.getByRole('heading', { name: `Salut ${child}` })).toBeVisible();
}

async function sessionCookies(page: Page): Promise<string[]> {
  return (await page.context().cookies())
    .filter(({ name }) => SESSION.test(name))
    .map(({ name, value }) => `${name}=${value}`);
}

async function choosePassword(page: Page): Promise<void> {
  await page.getByLabel('Mot de passe', { exact: true }).fill(NEW_PASSWORD);
  await page.getByLabel('Confirmer le mot de passe').fill(NEW_PASSWORD);
  await page.getByRole('button', { name: 'Enregistrer le mot de passe' }).click();
}

test('un lien vers un autre compte demande avant, et annuler ne change rien', async ({ page }) => {
  await family(page, 'lien-ouvert', 'Keita');
  await enterChildMode(page, 'Keita');
  const before = await sessionCookies(page);
  expect(before.length).toBeGreaterThan(0);

  const other = await accountWithLink('lien-autre');
  await page.goto(other.link);

  await expect(page).toHaveURL(CONFIRM);
  await expect(page.getByRole('heading', { name: 'Ouvrir ce compte ?' })).toBeVisible();
  await expect(page.getByText(other.email)).toBeVisible();
  await expect(page.getByText('Un autre compte est ouvert sur cet appareil.')).toBeVisible();
  expect(await sessionCookies(page)).toEqual(before);

  // Ce qui est mis de côté ne se lit ni dans la page, ni par un script, ni
  // hors de `/auth`.
  const pending = (await page.context().cookies()).find(({ name }) => name === 'ol_pending_link')!;
  expect(pending).toMatchObject({ httpOnly: true, path: '/auth', sameSite: 'Lax' });
  expect(await page.evaluate(() => document.cookie)).not.toContain('ol_pending_link');
  expect(await page.content()).not.toContain(pending.value);

  await page.getByRole('button', { name: 'Annuler' }).click();
  await expect(page.getByText('Ce lien ne peut plus servir')).toBeVisible();
  await expect(page.getByRole('link', { name: 'Recevoir un nouveau lien' })).toHaveAttribute(
    'href',
    '/mot-de-passe-oublie',
  );
  expect(await sessionCookies(page)).toEqual(before);
  await expectOpenAccount(page, 'Keita');

  // Refusé pour de bon : remis à la main, le cookie n'ouvre plus rien.
  await page.context().addCookies([pending]);
  await page.goto('/auth/confirmer');
  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page.getByText("Ce lien n'est plus valable.")).toBeVisible();
  expect(await sessionCookies(page)).toEqual(before);
  await expectOpenAccount(page, 'Keita');
});

test('continuer ferme le compte précédent et ouvre celui de l’adresse affichée', async ({
  page,
}) => {
  await family(page, 'lien-remplace', 'Keita');
  await enterChildMode(page, 'Keita');

  const other = await accountWithLink('lien-choisi');
  await page.goto(other.link);
  await expect(page.getByText(other.email)).toBeVisible();
  await page.getByRole('button', { name: 'Continuer' }).click();

  await expect(page.getByRole('heading', { name: 'Nouveau mot de passe' })).toBeVisible();
  // Ni l'enfant ni le mode enfant du compte précédent ne suivent.
  const names = (await page.context().cookies()).map(({ name }) => name);
  expect(names).not.toContain('ol_child');
  expect(names).not.toContain('ol_child_lock');
  expect(names).not.toContain('ol_pending_link');

  await choosePassword(page);
  await expect(page).toHaveURL(/\/bienvenue/);
  await parentClient(other.email, NEW_PASSWORD);
});

test('sur un autre appareil, le lien montre le compte puis fait son travail', async ({ page }) => {
  const { email, link } = await accountWithLink('lien-appareil');
  await page.goto(link);

  await expect(page).toHaveURL(CONFIRM);
  await expect(page.getByText(email)).toBeVisible();
  await expect(page.getByText('Un autre compte est ouvert')).toHaveCount(0);
  expect(await sessionCookies(page)).toEqual([]);

  // Une adresse est un seul mot : sur un petit téléphone, elle se coupe.
  await page.setViewportSize({ width: 320, height: 640 });
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(320);

  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page.getByRole('heading', { name: 'Nouveau mot de passe' })).toBeVisible();
  await choosePassword(page);
  await expect(page).toHaveURL(/\/bienvenue/);
  await parentClient(email, NEW_PASSWORD);
});

test("rouvrir le même lien ramène à l'écran qui attend, puis il ne sert plus", async ({ page }) => {
  const { email, link } = await accountWithLink('lien-rouvert');

  await page.goto(link);
  await expect(page.getByText(email)).toBeVisible();
  await page.goto(link);
  await expect(page).toHaveURL(CONFIRM);
  await expect(page.getByText(email)).toBeVisible();
  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page.getByRole('heading', { name: 'Nouveau mot de passe' })).toBeVisible();

  // La réponse donnée, le lien est bien fini.
  await page.context().clearCookies();
  await page.goto(link);
  await expect(page.getByText("Ce lien n'est plus valable.")).toBeVisible();
});

test("l'accord vaut pour l'adresse affichée, pas pour un second lien", async ({
  page,
  context,
}) => {
  const first = await accountWithLink('lien-premier');
  const second = await accountWithLink('lien-second');

  await page.goto(first.link);
  await expect(page.getByText(first.email)).toBeVisible();
  const tab = await context.newPage();
  await tab.goto(second.link);
  await expect(tab.getByText(second.email)).toBeVisible();

  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page.getByText(second.email)).toBeVisible();
  expect(await sessionCookies(page)).toEqual([]);
});

test('un lien « code » ne remplace pas non plus un autre compte sans le dire', async ({ page }) => {
  // L'inscription part de ce navigateur, puis un autre compte s'y connecte
  // avant que le lien ne soit suivi.
  const email = uniqueEmail('lien-code');
  await page.goto('/inscription');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe').fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Créer le compte' }).click();
  await expect(page.getByRole('heading', { name: 'Vérifiez votre boîte' })).toBeVisible();
  const link = await waitForEmailLink(email);

  const other = await account('lien-entre-temps');
  await page.goto('/connexion');
  await page.getByLabel('Adresse électronique').fill(other);
  await page.getByLabel('Mot de passe', { exact: true }).fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Se connecter' }).click();
  await expect(page).toHaveURL(/\/bienvenue/);
  const before = await sessionCookies(page);

  await page.goto(link);
  await expect(page).toHaveURL(CONFIRM);
  await expect(page.getByText(email)).toBeVisible();
  expect(await sessionCookies(page)).toEqual(before);

  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page).toHaveURL(/\/bienvenue/);
  expect(await sessionCookies(page)).not.toEqual(before);
});

/** Un membre de l'équipe dont le second facteur est déjà inscrit. */
async function staffWithFactor(
  browser: Browser,
  prefix: string,
): Promise<{ email: string; secret: string }> {
  const email = await account(prefix);
  await grantStaffRole(email, 'editor');
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto('/connexion?next=/admin/securite');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe', { exact: true }).fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Se connecter' }).click();
  await page.waitForURL((url) => url.pathname === '/admin/securite');
  const secret = await enrollSecondFactor(page);
  await context.close();
  return { email, secret };
}

test("un membre de l'équipe présente son second facteur avant de choisir un mot de passe", async ({
  page,
  browser,
}) => {
  const { email, secret } = await staffWithFactor(browser, 'lien-equipe');
  const link = await recoveryLink(email);
  await page.goto(link);
  await page.getByRole('button', { name: 'Continuer' }).click();

  await expect(page.getByText('Votre compte est protégé par un second facteur.')).toBeVisible();
  await expect(page.getByLabel('Confirmer le mot de passe')).toHaveCount(0);

  await page.getByLabel('Code à six chiffres').fill('12');
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText('Code refusé.')).toBeVisible();

  await submitCode(page, secret, 'Vérifier', /\/nouveau-mot-de-passe$/);
  await choosePassword(page);
  await expect(page).toHaveURL(/\/(admin|bienvenue)/);
  await parentClient(email, NEW_PASSWORD);
  await expect(parentClient(email, STRONG_PASSWORD)).rejects.toThrow();
});

test('dans les réglages, le second facteur passe aussi avant le nouveau mot de passe', async ({
  page,
}) => {
  const email = await family(page, 'reglages-equipe', 'Keita');
  await grantStaffRole(email, 'editor');
  const secret = await enrollSecondFactor(page);

  // Une connexion neuve, au mot de passe seul : le facteur reste à présenter.
  await page.context().clearCookies();
  await page.goto('/connexion');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe', { exact: true }).fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Se connecter' }).click();
  await page.waitForURL((url) => url.pathname !== '/connexion');

  await page.goto('/espace-parent/reglages');
  await expect(page.getByText('Votre compte est protégé par un second facteur.')).toBeVisible();
  await expect(page.getByLabel('Confirmer le mot de passe')).toHaveCount(0);
  await submitCode(page, secret, 'Vérifier', /\/espace-parent\/reglages$/);
  await expect(page.getByLabel('Confirmer le mot de passe')).toBeVisible();

  await page.getByLabel('Mot de passe', { exact: true }).fill(NEW_PASSWORD);
  await page.getByLabel('Confirmer le mot de passe').fill(NEW_PASSWORD);
  await page.getByRole('button', { name: 'Changer le mot de passe' }).click();
  await expect(page.getByRole('status')).toBeVisible();
  await parentClient(email, NEW_PASSWORD);
  await expect(parentClient(email, STRONG_PASSWORD)).rejects.toThrow();
});
