import { expect, test, type Page } from '@playwright/test';
import {
  adminClient,
  DEMO_ADMIN,
  DEMO_EDITOR,
  parentClient,
  staffSignIn,
  STRONG_PASSWORD,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * LES POINTS D'ENTRÉE DES APPLICATIONS, devant la vraie base (lot A5-S).
 *
 * Les épreuves unitaires prouvent l'ordre des appels avec de faux clients. Ici,
 * on prouve ce qu'elles ne peuvent pas : que le proxy laisse passer, que la base
 * reconnaît le jeton, et qu'une session sans second facteur n'ouvre rien.
 *
 * Rien ne sort de la pile locale : aucune invitation n'est envoyée, et aucune
 * formule existante n'est alignée.
 */

const PATHS = ['invitation', 'famille-test', 'formule-stripe', 'formules-etat'].map(
  (name) => `/api/admin/${name}`,
);
const RECONNECT = { error: 'error.OL004' };
const NOT_ADMIN = { error: 'error.OL032' };

const bearer = (token: string) => ({ authorization: `Bearer ${token}` });

/** Le jeton de mot de passe seul : aal1, même pour un administrateur. */
async function passwordToken(account: { email: string; password: string }): Promise<string> {
  const client = await parentClient(account.email, account.password);
  const { data } = await client.auth.getSession();
  return data.session?.access_token ?? '';
}

/**
 * Le jeton de la session ouverte dans ce navigateur, second facteur compris.
 *
 * L'application a le sien dans son coffre ; ici on lit celui que `@supabase/ssr`
 * a rangé dans le cookie, parfois découpé en morceaux.
 */
async function browserToken(page: Page): Promise<string> {
  const cookies = (await page.context().cookies())
    .filter(({ name }) => /^sb-.+-auth-token(\.\d+)?$/u.test(name))
    .sort((a, b) => a.name.localeCompare(b.name, 'en', { numeric: true }));
  const raw = decodeURIComponent(cookies.map(({ value }) => value).join(''));
  const json = raw.startsWith('base64-')
    ? Buffer.from(raw.slice('base64-'.length), 'base64url').toString('utf8')
    : raw;
  return (JSON.parse(json) as { access_token: string }).access_token;
}

test('sans jeton, le refus est une réponse et non une page de connexion', async ({ request }) => {
  for (const path of PATHS) {
    const response = await request.post(path, { data: {}, maxRedirects: 0 });
    expect(response.status()).toBe(401);
    expect(response.headers()['cache-control']).toBe('no-store');
    expect(await response.json()).toEqual(RECONNECT);
  }
});

test('un cookie d’administrateur ne remplace pas le jeton', async ({ page }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  for (const path of PATHS) {
    const response = await page.request.post(path, { data: {}, maxRedirects: 0 });
    expect(response.status()).toBe(401);
  }
});

test('un parent, un éditeur, et un administrateur sans second facteur sont refusés', async ({
  page,
  request,
}) => {
  const email = uniqueEmail('entree.refusee');
  const family = {
    display_name: 'Famille refusée',
    email,
    password: STRONG_PASSWORD,
    pin: '4812',
    children: [{ first_name: 'Nina', level_code: '4e' }],
  };

  await staffSignIn(page, DEMO_EDITOR.email, DEMO_EDITOR.password);
  const tokens = [
    await passwordToken({ email: 'parent.a@overlearn.test', password: 'demo-parent-a' }),
    await passwordToken(DEMO_ADMIN),
    await browserToken(page),
  ];

  for (const token of tokens) {
    for (const path of PATHS) {
      const response = await request.post(path, { data: family, headers: bearer(token) });
      expect(response.status()).toBe(403);
      expect(await response.json()).toEqual(NOT_ADMIN);
    }
  }
  expect(await userIdByEmail(email)).toBeNull();
});

test('un administrateur vérifié crée une famille, une seule fois', async ({ page, request }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  const headers = bearer(await browserToken(page));
  const create = (email: string) =>
    request.post('/api/admin/famille-test', {
      headers,
      data: {
        display_name: 'Famille des applications',
        email,
        password: STRONG_PASSWORD,
        pin: '4812',
        children: [{ first_name: 'Nina', level_code: '4e' }],
      },
    });

  // Une adresse qui pourrait appartenir à quelqu'un : aucun compte n'est créé.
  const real = `famille.${Date.now()}@example.com`;
  const refused = await create(real);
  expect([refused.status(), await refused.json()]).toEqual([400, { error: 'error.OL055' }]);
  expect(await userIdByEmail(real)).toBeNull();

  const email = uniqueEmail('entree.famille');
  const created = await create(email);
  expect([created.status(), await created.json()]).toEqual([
    200,
    { ok: 'admin.simulation.created' },
  ]);

  const { data: parent } = await adminClient()
    .from('parents')
    .select('is_test_account')
    .eq('id', (await userIdByEmail(email)) ?? '')
    .single();
  expect(parent?.is_test_account).toBe(true);

  const again = await create(email);
  expect([again.status(), await again.json()]).toEqual([
    409,
    { error: 'admin.simulation.emailTaken' },
  ]);

  // Les deux autres chemins sont ouverts, et refusent sans rien envoyer.
  const invitation = await request.post('/api/admin/invitation', {
    headers,
    data: { email, role: 'owner' },
  });
  expect(invitation.status()).toBe(400);
  const plan = await request.post('/api/admin/formule-stripe', {
    headers,
    data: { code: 'formule-inconnue' },
  });
  expect([plan.status(), await plan.json()]).toEqual([
    409,
    { error: 'admin.plans.stripe.skipped' },
  ]);
});

test('un administrateur vérifié lit l’état de chaque formule, et rien de plus', async ({
  page,
  request,
}) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  const response = await request.post('/api/admin/formules-etat', {
    headers: bearer(await browserToken(page)),
    data: {},
  });
  expect(response.status()).toBe(200);
  expect(response.headers()['cache-control']).toBe('no-store');

  const body = (await response.json()) as { stripe: unknown; plans: Record<string, unknown> };
  expect(Object.keys(body).sort()).toEqual(['plans', 'stripe']);
  expect(typeof body.stripe).toBe('boolean');

  const { data: plans } = await adminClient().from('plans').select('code');
  expect(plans?.length).toBeGreaterThan(0);
  expect(Object.keys(body.plans).sort()).toEqual((plans ?? []).map(({ code }) => code).sort());
  for (const state of Object.values(body.plans)) {
    expect(['synced', 'unsynced', null]).toContain(state);
  }
});
