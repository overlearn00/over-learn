import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  enterChildMode,
  parentClient,
  signUpAndConfirm,
  STRONG_PASSWORD,
  uniqueEmail,
  unlockWithPin,
  userIdByEmail,
  waitForEmailLink,
} from './helpers';

/**
 * CHOISIR UN MOT DE PASSE EST UN GESTE D'ADULTE (ADR 0095).
 *
 * Deux portes, et deux seulement : le lien reçu par courriel, qui ouvre
 * `/nouveau-mot-de-passe` pour quelques minutes, et les réglages de l'espace
 * parent, code compris. Chaque refus est vérifié deux fois : sur la page, et
 * sur l'action, qui peut être appelée sans passer par la page.
 */

const PIN = '7391';
const CHILD = 'Keita';
const NEW_PASSWORD = 'mot-de-passe-choisi-ensuite-2';
const EXPIRED_LINK = "Ce lien n'est plus valable.";

async function family(page: Page, prefix: string): Promise<string> {
  const email = uniqueEmail(prefix);
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, 'ce2');
  return email;
}

/**
 * `shape` : `hash` est le lien de nos modèles de courriel ; `code` est celui du
 * modèle par défaut de Supabase, qui passe par GoTrue et revient avec `?code=`.
 */
async function openRecoveryLink(
  page: Page,
  email: string,
  shape: 'hash' | 'code' = 'hash',
): Promise<void> {
  await page.goto('/mot-de-passe-oublie');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByRole('button', { name: 'Envoyer le lien' }).click();
  await expect(page.getByRole('status')).toContainText('le lien vient de partir');

  const link = await waitForEmailLink(email);
  expect(link).toContain('type=recovery');
  await page.goto(shape === 'hash' ? link : throughVerify(link));
  await expect(page.getByRole('heading', { name: 'Nouveau mot de passe' })).toBeVisible();
}

function throughVerify(link: string): string {
  const verify = new URL('/auth/v1/verify', process.env.NEXT_PUBLIC_SUPABASE_URL);
  verify.searchParams.set('token', new URL(link).searchParams.get('token_hash')!);
  verify.searchParams.set('type', 'recovery');
  verify.searchParams.set(
    'redirect_to',
    'http://127.0.0.1:3000/auth/callback?next=/nouveau-mot-de-passe',
  );
  return verify.toString();
}

async function submitNewPassword(page: Page, button: string): Promise<void> {
  await page.getByLabel('Mot de passe', { exact: true }).fill(NEW_PASSWORD);
  await page.getByLabel('Confirmer le mot de passe').fill(NEW_PASSWORD);
  await page.getByRole('button', { name: button }).click();
}

/**
 * La preuve qui compte : quel mot de passe ouvre le compte. L'écran d'arrivée
 * ne dit pas si l'écriture a eu lieu.
 */
async function expectPassword(email: string, accepted: string, rejected: string): Promise<void> {
  await parentClient(email, accepted);
  await expect(parentClient(email, rejected)).rejects.toThrow();
}

/**
 * Envoie l'action par une adresse que le proxy ne garde pas. Une action serveur
 * est désignée par son identifiant, pas par la page qui l'affiche : c'est donc
 * à elle de vérifier, et c'est ce que ces tests mesurent.
 */
async function postActionsThrough(page: Page, from: string, to: string): Promise<void> {
  await page.route(
    (url) => url.pathname === from,
    async (route) => {
      const request = route.request();
      if (request.method() !== 'POST') return route.continue();
      return route.continue({ url: new URL(to, request.url()).toString() });
    },
  );
}

test('en mode enfant, la page du nouveau mot de passe renvoie au code parental', async ({
  page,
}) => {
  await family(page, 'mdp-enfant-page');
  await enterChildMode(page, CHILD);

  await page.goto('/nouveau-mot-de-passe');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await expect(page.getByLabel('Confirmer le mot de passe')).toHaveCount(0);

  // Le parent, lui, passe avec son code, et arrive là où un mot de passe se change.
  await unlockWithPin(page, PIN);
  await expect(page).toHaveURL(/\/espace-parent\/reglages/);
});

test("le mode enfant referme l'action, même depuis un écran resté ouvert", async ({
  page,
  context,
}) => {
  const email = await family(page, 'mdp-enfant-action');

  // Le parent suit son lien, puis laisse l'onglet et rend l'appareil.
  await openRecoveryLink(page, email);
  const child = await context.newPage();
  await enterChildMode(child, CHILD);

  await submitNewPassword(page, 'Enregistrer le mot de passe');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await expectPassword(email, STRONG_PASSWORD, NEW_PASSWORD);

  // Et le mode enfant est toujours engagé.
  await child.goto('/espace-parent');
  await expect(child).toHaveURL(/\/espace-parent\/verrou/);
});

test('en mode enfant, le changement des réglages demande un cookie signé, pas un cookie présent', async ({
  page,
  context,
}) => {
  const email = await family(page, 'mdp-enfant-reglages');

  await page.goto('/espace-parent/reglages');
  const child = await context.newPage();
  await enterChildMode(child, CHILD);

  // Le proxy ne regarde que la présence du cookie ; l'action, sa signature.
  await context.addCookies([
    { name: 'ol_parent_unlocked', value: 'ok', url: 'http://127.0.0.1:3000' },
  ]);
  await submitNewPassword(page, 'Changer le mot de passe');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await expectPassword(email, STRONG_PASSWORD, NEW_PASSWORD);
});

test('sans lien reçu, ni la page ni son action ne changent le mot de passe', async ({
  page,
  context,
}) => {
  const email = await family(page, 'mdp-sans-lien');

  // La page : une session ouverte ne suffit pas, et l'écran proposé permet de
  // demander un lien.
  await page.goto('/nouveau-mot-de-passe');
  await expect(page).toHaveURL(/\/mot-de-passe-oublie/);
  await expect(page.getByText(EXPIRED_LINK)).toBeVisible();

  // La destination demandée dans l'adresse n'est pas une preuve non plus.
  await page.goto('/auth/callback?next=/nouveau-mot-de-passe');
  await page.goto('/nouveau-mot-de-passe');
  await expect(page).toHaveURL(/\/mot-de-passe-oublie/);

  // L'action : la page a été ouverte par un vrai lien, puis la preuve a expiré.
  await openRecoveryLink(page, email);
  await context.clearCookies({ name: 'ol_password_link' });
  await submitNewPassword(page, 'Enregistrer le mot de passe');
  await expect(page).toHaveURL(/\/mot-de-passe-oublie/);
  await expectPassword(email, STRONG_PASSWORD, NEW_PASSWORD);
});

test('une preuve écrite à la main ou venue du compte voisin ne vaut rien', async ({
  page,
  context,
}) => {
  const neighbour = await family(page, 'mdp-voisin');
  await openRecoveryLink(page, neighbour);
  const cookies = await context.cookies();
  const borrowed = cookies.find(({ name }) => name === 'ol_password_link');
  expect(borrowed?.httpOnly).toBe(true);
  await context.clearCookies();

  await family(page, 'mdp-preuve');
  for (const value of ['link', borrowed!.value]) {
    await context.addCookies([{ ...borrowed!, value }]);
    await page.goto('/nouveau-mot-de-passe');
    await expect(page).toHaveURL(/\/mot-de-passe-oublie/);
  }
});

test('le lien reçu fonctionne sur un appareil resté en mode enfant, et une seule fois', async ({
  page,
}) => {
  const email = await family(page, 'mdp-lien');
  await enterChildMode(page, CHILD);

  // Le parcours complet, boîte de réception comprise, sans jamais taper le code.
  await openRecoveryLink(page, email);
  await submitNewPassword(page, 'Enregistrer le mot de passe');
  await expect(page).toHaveURL(/\/qui-joue/);
  await expectPassword(email, NEW_PASSWORD, STRONG_PASSWORD);

  // Le mot de passe vaut mieux que le code : l'espace parent est ouvert.
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();

  // La preuve a servi : la page ne se rouvre pas.
  await page.goto('/nouveau-mot-de-passe');
  await expect(page).toHaveURL(/\/mot-de-passe-oublie/);
});

test('un lien revenu avec un code vaut un lien de réinitialisation', async ({ page }) => {
  const email = await family(page, 'mdp-lien-code');

  await openRecoveryLink(page, email, 'code');
  await submitNewPassword(page, 'Enregistrer le mot de passe');
  await expect(page).toHaveURL(/\/qui-joue/);
  await expectPassword(email, NEW_PASSWORD, STRONG_PASSWORD);
});

test('en mode enfant, le code parental ne se réinitialise pas sans se reconnecter', async ({
  page,
  context,
}) => {
  // La connexion a moins de cinq minutes : la base accepterait. C'est
  // l'appareil passé en mode enfant qui doit suffire à refuser.
  const email = await family(page, 'mdp-code-oublie');

  await page.goto('/espace-parent/code/oublie');
  const child = await context.newPage();
  await enterChildMode(child, CHILD);

  await page.getByLabel('Nouveau code').fill('1234');
  await page.getByLabel('Confirmer le code').fill('1234');
  await page.getByRole('button', { name: 'Réinitialiser le code' }).click();
  await expect(page.getByText('Par sécurité, reconnectez-vous').first()).toBeVisible();
  // Rechargée, la page ne propose plus que la reconnexion.
  await expect(page.getByLabel('Nouveau code')).toHaveCount(0);

  const { data } = await (
    await parentClient(email, STRONG_PASSWORD)
  ).rpc('verify_parent_pin', { p_pin: PIN });
  expect(data).toBe('ok');
});

test('en mode enfant, un profil ne se crée ni ne se modifie sans le code', async ({
  page,
  context,
}) => {
  await family(page, 'mdp-profil');

  await page.goto('/espace-parent/enfants');
  await page.getByRole('link', { name: 'Modifier' }).first().click();
  await expect(page.getByLabel('Prénom')).toBeVisible();
  const profilePath = new URL(page.url()).pathname;
  const childId = profilePath.split('/').at(-1)!;

  const creation = await context.newPage();
  await creation.goto('/espace-parent/enfants/nouveau');

  const child = await context.newPage();
  await enterChildMode(child, CHILD);

  await postActionsThrough(page, profilePath, '/connexion');
  await page.getByLabel('Prénom').fill('Autre');
  await page.getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);

  await postActionsThrough(creation, '/espace-parent/enfants/nouveau', '/connexion');
  await creation.getByLabel('Prénom').fill('Second');
  await creation.locator('main form').first().getByRole('button').click();
  await expect(creation).toHaveURL(/\/espace-parent\/verrou/);

  const admin = adminClient();
  const { data: kept } = await admin
    .from('children')
    .select('first_name, parent_id')
    .eq('id', childId)
    .single();
  expect(kept!.first_name).toBe(CHILD);
  const { count } = await admin
    .from('children')
    .select('id', { count: 'exact', head: true })
    .eq('parent_id', kept!.parent_id);
  expect(count).toBe(1);
});

test("en mode enfant, une nouvelle version des textes attend l'accord d'un adulte", async ({
  page,
}) => {
  const email = await family(page, 'mdp-consentement');
  const userId = (await userIdByEmail(email))!;

  await enterChildMode(page, CHILD);

  // L'accord manque de nouveau pendant que l'enfant joue : même effet qu'une
  // version publiée entre-temps, sans toucher aux textes que les autres tests
  // lisent.
  const { error } = await adminClient().from('consents').delete().eq('parent_id', userId);
  expect(error).toBeNull();

  await page.goto('/enfant');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);

  // Le code d'abord, le consentement ensuite : aucun des deux ne bloque l'autre.
  await unlockWithPin(page, PIN);
  await acceptConsent(page);
  await expect(page).not.toHaveURL(/\/bienvenue$/);
  const { count } = await adminClient()
    .from('consents')
    .select('id', { count: 'exact', head: true })
    .eq('parent_id', userId);
  expect(count).toBe(1);
});

test('le code oublié garde sa sortie quand une nouvelle version des textes attend', async ({
  page,
}) => {
  const email = await family(page, 'mdp-oubli-consentement');
  const userId = (await userIdByEmail(email))!;
  await enterChildMode(page, CHILD);
  const { error } = await adminClient().from('consents').delete().eq('parent_id', userId);
  expect(error).toBeNull();

  await page.goto('/espace-parent/code/oublie');
  await expect(page.getByRole('heading', { name: 'Code parental oublié' })).toBeVisible();
  await page.getByRole('button', { name: 'Me reconnecter' }).click();
  await expect(page).toHaveURL(/\/connexion/);
});

test('un compte sans code parental atteint le consentement, marqueur enfant ou non', async ({
  page,
}) => {
  const email = await family(page, 'mdp-sans-code');
  const userId = (await userIdByEmail(email))!;
  await enterChildMode(page, CHILD);
  const admin = adminClient();
  expect((await admin.from('consents').delete().eq('parent_id', userId)).error).toBeNull();
  expect(
    (await admin.from('parents').update({ pin_hash: null }).eq('id', userId)).error,
  ).toBeNull();

  await page.goto('/bienvenue');
  await acceptConsent(page);
  await expect(page).toHaveURL(/\/bienvenue\/code/);
});
