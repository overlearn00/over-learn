import { createHmac } from 'node:crypto';
import { expect, test, type APIRequestContext, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  enterChildMode,
  parentClient,
  signIn,
  STRONG_PASSWORD,
  uniqueEmail,
} from '../e2e/helpers';
import { CRON_SECRET, WEBHOOK_SECRET } from '../playwright.webhook.config';
import { fakeStripe } from './faux-stripe';

/**
 * L'ABONNEMENT, DE BOUT EN BOUT (ADR 0098) : le vrai site, la vraie base, un faux Stripe.
 *
 * Chaque test regarde les DEUX côtés : ce que lit le parent, et ce que Stripe prélèverait
 * ensuite. Un écran juste devant un contrat oublié serait le pire des deux.
 */

const PAGE = '/espace-parent/abonnement';
const PIN = '4826';
const CHOOSE = { name: 'Choisir cette formule' };
const CANCEL = 'Résilier votre contrat';

/** Une préparation qui échoue arrête le test ici, pas une minute plus loin. */
async function sure(write: PromiseLike<{ error: unknown }>): Promise<void> {
  expect((await write).error).toBeNull();
}

test.beforeEach(async () => {
  // Les prix concordent : la formule en base décide, comme après une synchronisation.
  const { data, error } = await adminClient()
    .from('plans')
    .select('amount_cents, currency, billing_interval, stripe_lookup_key')
    .eq('code', 'famille-mensuel')
    .single();
  if (error) throw error;
  await fakeStripe.reset({
    amount: data.amount_cents,
    currency: String(data.currency).toLowerCase(),
    interval: data.billing_interval,
    lookupKey: data.stripe_lookup_key,
  });
  await sure(adminClient().from('stripe_cancellations').delete().neq('stripe_reference', ''));
  await sure(adminClient().from('billing_alerts').delete().eq('kind', 'refund_due'));
});

/**
 * LE CONTENU DE CES TESTS, créé puis retiré ici. Ils tournent après les autres parcours, sur
 * la même base, et l'un d'eux supprime le contenu de démonstration : rien n'est supposé déjà
 * publié.
 */
const QUESTION = 'Quelle phrase dit la même chose, pour les tests du paiement ?';
const made: { table: 'texts' | 'exercises'; id: string }[] = [];

async function publish(table: 'texts' | 'exercises', fields: Record<string, unknown>) {
  const { data, error } = await adminClient()
    .from(table)
    .insert({ subject_code: 'francais', level_code: 'ce2', status: 'published', ...fields })
    .select('id')
    .single();
  if (error) throw error;
  made.push({ table, id: data.id });
}

/** Une question de français de CE2, la première de toute série d'Awa. */
const publishExercise = () =>
  publish('exercises', {
    type: 'reformulation',
    created_at: '2000-01-01T00:00:00Z',
    correct_choice_id: 'a',
    content: {
      fr: {
        prompt: QUESTION,
        choices: [
          { id: 'a', label: 'La bonne' },
          { id: 'b', label: 'La mauvaise' },
        ],
        explanation: 'Parce que les deux phrases ont le même sens.',
      },
    },
  });

async function publishText(): Promise<string> {
  const slug = `paiement-${Date.now()}`;
  const theme = await adminClient()
    .from('themes')
    .upsert({ slug: 'paiement', label: { fr: 'Paiement' }, status: 'published' });
  if (theme.error) throw theme.error;
  await publish('texts', {
    slug,
    theme_slug: 'paiement',
    title: { fr: 'Un texte pour les tests du paiement' },
    body: { fr: 'Un corps de texte.' },
  });
  return slug;
}

test.afterEach(async () => {
  for (const { table, id } of made.splice(0)) {
    const { error } = await adminClient().from(table).delete().eq('id', id);
    expect(error).toBeNull();
  }
  const { error } = await adminClient().from('themes').delete().eq('slug', 'paiement');
  expect(error).toBeNull();
});

interface Family {
  id: string;
  email: string;
}

/** Une famille qui a fini sa mise en route, sur l'écran d'abonnement. */
async function family(page: Page): Promise<Family> {
  const email = uniqueEmail('paiement');
  const { data, error } = await adminClient().auth.admin.createUser({
    email,
    password: STRONG_PASSWORD,
    email_confirm: true,
  });
  if (error) throw error;
  await signIn(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, 'Awa', 'ce2');
  await page.goto(PAGE);
  await expect(page.getByRole('heading', { level: 1, name: 'Abonnement' })).toBeVisible();
  return { id: data.user.id, email };
}

/** Choisir la formule, et attendre la page de Stripe. Rend la session ouverte. */
async function choose(page: Page): Promise<string> {
  await page.getByRole('button', CHOOSE).first().click();
  await page.waitForURL(/\/payer\/cs_test_/u);
  return page.url().split('/').pop() as string;
}

/** Une famille abonnée, revenue de Stripe. */
async function subscriber(page: Page) {
  const parent = await family(page);
  const session = await choose(page);
  const { subscription } = await fakeStripe.pay(session);
  await page.goto(`${PAGE}/retour?session_id=${session}`);
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  return { parent, subscription };
}

let serial = 0;
async function send(
  request: APIRequestContext,
  type: string,
  object: Record<string, unknown>,
): Promise<number> {
  const body = JSON.stringify({
    id: `evt_${Date.now()}_${(serial += 1)}`,
    object: 'event',
    type,
    data: { object },
  });
  const timestamp = Math.floor(Date.now() / 1000);
  const signature = createHmac('sha256', WEBHOOK_SECRET)
    .update(`${timestamp}.${body}`)
    .digest('hex');
  const response = await request.post('/api/stripe/webhook', {
    headers: {
      'content-type': 'application/json',
      'stripe-signature': `t=${timestamp},v1=${signature}`,
    },
    data: body,
  });
  return response.status();
}

const changed = (request: APIRequestContext, id: string) =>
  send(request, 'customer.subscription.updated', { id, object: 'subscription', metadata: {} });

async function stored(parentId: string) {
  const { data } = await adminClient()
    .from('subscriptions')
    .select('status, stripe_subscription_id, cancel_at')
    .eq('parent_id', parentId)
    .maybeSingle();
  return data;
}

const live = async () =>
  (await fakeStripe.state()).subscriptions.filter((s) => s.status === 'active');
const openSessions = async () =>
  (await fakeStripe.state()).sessions.filter((s) => s.status === 'open');
const statusOf = async (id: string) =>
  (await fakeStripe.state()).subscriptions.find((s) => s.id === id)?.status;
const waiting = async () =>
  (await adminClient().from('stripe_cancellations').select('stripe_reference').is('done_at', null))
    .data ?? [];
const alertsOn = async (reference: string) =>
  (
    await adminClient()
      .from('billing_alerts')
      .select('kind')
      .eq('stripe_reference', reference)
      .is('resolved_at', null)
  ).data?.map((alert) => alert.kind);
/** Les factures à rembourser. */
const refundsDue = async () =>
  (
    await adminClient()
      .from('billing_alerts')
      .select('stripe_reference')
      .eq('kind', 'refund_due')
      .is('resolved_at', null)
  ).data?.map((alert) => alert.stripe_reference);
const rattrapage = (request: APIRequestContext, secret = CRON_SECRET) =>
  request.get('/api/stripe/rattrapage', { headers: { authorization: `Bearer ${secret}` } });

// ===================================================================== acheter
test('revenir en arrière ne laisse qu’un paiement possible, et un abonné ne paie pas deux fois', async ({
  page,
  context,
}) => {
  await family(page);
  const old = await context.newPage();
  await old.goto(PAGE);

  const first = await choose(page);
  await page.goto(PAGE);
  const second = await choose(page);
  expect(second).not.toBe(first);
  expect((await openSessions()).map((s) => s.id)).toEqual([second]);

  await fakeStripe.pay(second);
  await page.goto(`${PAGE}/retour?session_id=${second}`);
  await expect(page.getByText("Merci ! L'abonnement est enregistré.")).toBeVisible();
  await expect(page.getByText('Votre formule : Formule mensuelle')).toBeVisible();
  await expect(page.getByText(/Prochain prélèvement\s: .+€, le /u)).toBeVisible();
  await expect(page.getByRole('button', CHOOSE)).toHaveCount(0);

  // L'onglet resté ouvert montre encore l'ancien écran : Stripe, lui, sait.
  await old.getByRole('button', CHOOSE).first().click();
  await expect(old.getByText('Vous avez déjà un abonnement.')).toBeVisible();
  expect(await openSessions()).toHaveLength(0);
  expect(await live()).toHaveLength(1);
});

test('un abonnement que le site ignore encore est vu chez Stripe avant d’ouvrir un paiement', async ({
  page,
}) => {
  await family(page);
  const session = await choose(page);
  // Payé, mais ni retour ni webhook : la base ne sait rien.
  await fakeStripe.pay(session);
  await page.goto(PAGE);
  await page.getByRole('button', CHOOSE).first().click();

  await expect(page.getByText('Vous avez déjà un abonnement.')).toBeVisible();
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  expect(await openSessions()).toHaveLength(0);
});

test('deux clics simultanés ouvrent un seul paiement', async ({ page, context }) => {
  await family(page);
  // Un premier paiement, abandonné : le client Stripe existe. Sans lui, le jeton du bail
  // suffirait à écarter une des deux demandes, et le bail lui-même ne serait pas éprouvé.
  const abandoned = await choose(page);
  await page.goto(PAGE);
  const other = await context.newPage();
  await other.goto(PAGE);

  // Stripe répond lentement : la seconde demande arrive pendant que la première travaille.
  await fakeStripe.set({ latency: 400 });
  await Promise.all([
    page.getByRole('button', CHOOSE).first().click(),
    other.getByRole('button', CHOOSE).first().click(),
  ]);
  const settled = /\/payer\/cs_test_|[?&]e=/u;
  await Promise.all([page.waitForURL(settled), other.waitForURL(settled)]);

  // Une seule session CRÉÉE de plus, et non une seule restée ouverte : la seconde demande n'a pas
  // été rattrapée après coup, elle n'est jamais partie.
  const { log, sessions } = await fakeStripe.state();
  expect(log.filter((line) => line === 'POST /v1/checkout/sessions')).toHaveLength(2);
  expect(sessions.filter((session) => session.id !== abandoned)).toHaveLength(1);
  expect(await openSessions()).toHaveLength(1);
  expect(
    [page.url(), other.url()].filter((url) => /e=billing\.checkout\.busy/u.test(url)),
  ).toHaveLength(1);
});

test('aucun essai Stripe ne s’ajoute, même si une formule en porte un', async ({ page }) => {
  const plans = adminClient().from('plans');
  await sure(plans.update({ trial_days: 14 }).eq('code', 'famille-mensuel'));
  try {
    await family(page);
    await choose(page);
    const [session] = await openSessions();
    expect(session?.request.subscription_data).not.toHaveProperty('trial_period_days');
  } finally {
    await sure(adminClient().from('plans').update({ trial_days: 0 }).eq('code', 'famille-mensuel'));
  }
});

test('un retour avant la confirmation le dit, sans proposer de payer encore', async ({ page }) => {
  await family(page);
  const session = await choose(page);
  const { subscription } = await fakeStripe.pay(session, 'incomplete');

  await page.goto(`${PAGE}/retour?session_id=${session}`);
  await expect(page.getByText('Votre paiement est en cours de confirmation.')).toBeVisible();
  await expect(page.getByRole('button', CHOOSE)).toHaveCount(0);

  await fakeStripe.change(subscription.id, { status: 'active' });
  await changed(page.request, subscription.id);
  await page.getByRole('link', { name: 'Actualiser' }).click();
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  await expect(page.getByText('Votre paiement est en cours de confirmation.')).toHaveCount(0);
});

test('la session d’une autre famille n’ouvre rien', async ({ page, browser }) => {
  const visitor = await (await browser.newContext()).newPage();
  const other = await family(visitor);
  const session = await choose(visitor);
  await fakeStripe.pay(session);

  const parent = await family(page);
  await page.goto(`${PAGE}/retour?session_id=${session}`);
  await expect(page.getByText('Aucun abonnement', { exact: true })).toBeVisible();
  expect(await stored(parent.id)).toBeNull();
  expect(await stored(other.id)).toBeNull();
  await visitor.context().close();
});

test('Stripe en panne : une phrase, et rien n’est perdu', async ({ page }) => {
  const { subscription } = await subscriber(page);
  await fakeStripe.set({ down: true });
  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();
  await expect(page.getByText("Nous n'avons pas pu confirmer")).toBeVisible();
  await fakeStripe.set({ down: false });
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  expect((await live()).map((s) => s.id)).toEqual([subscription.id]);
});

test('Stripe en panne au moment d’acheter : une phrase, puis l’achat repart', async ({ page }) => {
  await family(page);
  await fakeStripe.set({ down: true });
  await page.getByRole('button', CHOOSE).first().click();
  await expect(page.getByText('Le service de paiement ne répond pas')).toBeVisible();
  await fakeStripe.set({ down: false });
  await choose(page);
});

// ==================================================================== événements
test('un événement de l’ancien contrat n’écrase pas le nouveau', async ({ page, request }) => {
  const { parent, subscription } = await subscriber(page);
  const old = await fakeStripe.subscription({
    customer: subscription.customer,
    status: 'canceled',
    created: Math.floor(Date.now() / 1000) - 90 * 86_400,
    metadata: { parent_id: parent.id },
  });
  expect(await changed(request, old.id)).toBe(200);
  expect(await stored(parent.id)).toMatchObject({
    status: 'active',
    stripe_subscription_id: subscription.id,
  });
});

test('une lecture lente n’écrase pas une lecture plus récente', async ({ page, request }) => {
  const { parent, subscription } = await subscriber(page);

  // Le premier événement lit « actif », et ne reçoit la réponse que deux secondes après.
  await fakeStripe.slow(subscription.id, 2000);
  const slow = changed(request, subscription.id);
  await page.waitForTimeout(500);

  await fakeStripe.change(subscription.id, { status: 'canceled' });
  expect(await changed(request, subscription.id)).toBe(200);
  expect(await slow).toBe(200);

  expect((await stored(parent.id))?.status).toBe('canceled');
});

test('deux contrats malgré tout : l’accès tient, et l’équipe est prévenue', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  const second = await fakeStripe.subscription({
    customer: subscription.customer,
    metadata: { parent_id: parent.id },
  });
  await changed(request, second.id);

  const alerts = () =>
    adminClient()
      .from('billing_alerts')
      .select('kind')
      .eq('parent_id', parent.id)
      .is('resolved_at', null);
  expect((await alerts()).data).toEqual([{ kind: 'double_subscription' }]);

  // Résilier arrête les deux : un parent ne sait pas qu'il en a deux.
  await page.goto(PAGE);
  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();
  await expect(page.getByText('Votre contrat est résilié.')).toBeVisible();
  expect((await live()).every((s) => s.cancel_at_period_end)).toBe(true);
});

// ====================================================================== résilier
test('résilier, voir la vraie date de fin, puis changer d’avis', async ({ page }) => {
  await subscriber(page);
  await page.locator('summary', { hasText: CANCEL }).click();
  await expect(page.getByText("Votre abonnement s'arrêtera le")).toBeVisible();
  await page.getByRole('button', { name: CANCEL }).click();

  await expect(page.getByText('Votre contrat est résilié.')).toBeVisible();
  await expect(page.getByText('Abonnement résilié')).toBeVisible();
  await expect(page.getByText(/Accès ouvert jusqu'au/u)).toBeVisible();
  await expect(page.getByText('Prochain prélèvement')).toHaveCount(0);
  await expect(page.getByText('Prochain renouvellement')).toHaveCount(0);
  await expect(page.getByRole('button', CHOOSE)).toHaveCount(0);
  expect((await live())[0]?.cancel_at_period_end).toBe(true);

  await page.getByRole('button', { name: 'Garder mon abonnement' }).click();
  await expect(page.getByText('Votre abonnement continue.')).toBeVisible();
  await expect(page.getByText('Prochain prélèvement')).toBeVisible();
  expect((await live())[0]?.cancel_at_period_end).toBe(false);
});

test('une résiliation dont la réponse se perd est relue chez Stripe', async ({ page }) => {
  await subscriber(page);
  await fakeStripe.set({ unclear: 'once' });
  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();

  await expect(page.getByText('Votre contrat est résilié.')).toBeVisible();
  await expect(page.getByText('Abonnement résilié')).toBeVisible();
});

test('si Stripe ne peut pas être relu, l’écran ne prétend pas que rien n’a changé', async ({
  page,
}) => {
  const { parent } = await subscriber(page);
  await fakeStripe.set({ unclear: 'then-down' });
  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();

  await expect(page.getByText("Nous n'avons pas pu confirmer")).toBeVisible();
  await expect(page.getByText("Rien n'a été")).toHaveCount(0);
  // Un autre message d'abord : celui qu'on attend ne peut alors venir que de ce clic.
  await page.goto(`${PAGE}?e=billing.check.wait`);
  await expect(page.getByText("Nous n'avons pas pu confirmer")).toHaveCount(0);
  expect(await checkAskedAt(parent.id)).toBeNull();
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText("Nous n'avons pas pu confirmer")).toBeVisible();
  expect(await checkAskedAt(parent.id)).not.toBeNull();

  // Aussitôt après : on attend une minute, et le bouton reste là.
  await fakeStripe.set({ down: false });
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText("Une vérification vient d'être faite")).toBeVisible();
  await expect(page.getByText('Abonnement résilié')).toHaveCount(0);

  await minutePassed(parent.id);
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText("Nous n'avons pas pu confirmer")).toHaveCount(0);
  await expect(page.getByText('Abonnement résilié')).toBeVisible();
  expect((await live())[0]?.cancel_at_period_end).toBe(true);
});

test('un paiement en retard se résilie tout de suite', async ({ page }) => {
  const { subscription } = await subscriber(page);
  await fakeStripe.change(subscription.id, { status: 'past_due' });
  await changed(page.request, subscription.id);
  await page.goto(PAGE);
  await expect(page.getByText("Le dernier paiement n'est pas passé. Vérifiez")).toBeVisible();

  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();
  await expect(page.getByText('Votre contrat est résilié. Plus rien')).toBeVisible();
  expect((await fakeStripe.state()).subscriptions[0]?.status).toBe('canceled');
});

test('sans portail configuré, la sortie reste ouverte', async ({ page }) => {
  await subscriber(page);
  await fakeStripe.set({ portal: false });
  await page.getByRole('button', { name: 'Gérer ma carte et mes factures' }).click();
  await expect(page.getByText('Vous pouvez toujours résilier')).toBeVisible();
  await expect(page.locator('summary', { hasText: CANCEL })).toBeVisible();

  await fakeStripe.set({ portal: true });
  await page.getByRole('button', { name: 'Gérer ma carte et mes factures' }).click();
  await page.waitForURL(/\/portail$/u);
});

// ============================================================ supprimer le compte
test('supprimer le compte sur le site arrête l’abonnement aussitôt', async ({ page }) => {
  const { parent } = await subscriber(page);
  await page.goto('/espace-parent/reglages');
  await expect(page.getByText('Si vous avez un abonnement, il est résilié')).toBeVisible();
  await page.getByLabel('Je comprends que la suppression est définitive').check();
  await page.getByLabel('Pour confirmer, saisissez SUPPRIMER').fill('SUPPRIMER');
  await page.getByLabel('Code parental').fill(PIN);
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();
  await expect(page.getByRole('status')).toContainText('Compte supprimé');

  expect(await live()).toHaveLength(0);
  expect(await waiting()).toHaveLength(0);
  expect(await stored(parent.id)).toBeNull();
});

test('supprimé depuis une application : la tâche planifiée résilie, et reprend après une panne', async ({
  page,
  request,
}) => {
  const { parent } = await subscriber(page);
  const app = await parentClient(parent.email, STRONG_PASSWORD);
  const { data } = await app.rpc('delete_account', {
    p_parent_id: parent.id,
    p_confirmation: 'SUPPRIMER',
    p_pin: PIN,
  });
  expect(data).toBe('ok');
  // Le contrat connu, et le client chez Stripe.
  expect(await waiting()).toHaveLength(2);

  const run = (secret: string) => rattrapage(request, secret);
  expect((await run('faux')).status()).toBe(401);
  expect(await live()).toHaveLength(1);

  await fakeStripe.set({ down: true });
  expect((await run(CRON_SECRET)).status()).toBe(500);
  expect(await waiting()).toHaveLength(2);

  await fakeStripe.set({ down: false });
  await sure(
    adminClient()
      .from('stripe_cancellations')
      .update({ next_attempt_at: new Date(0).toISOString() })
      .neq('stripe_reference', ''),
  );
  expect((await run(CRON_SECRET)).status()).toBe(200);
  expect(await live()).toHaveLength(0);
  expect(await waiting()).toHaveLength(0);
});

test('un paiement ouvert avant la suppression ne peut plus aboutir', async ({ page, request }) => {
  const parent = await family(page);
  await choose(page);
  await sure(adminClient().auth.admin.deleteUser(parent.id));

  await request.get('/api/stripe/rattrapage', {
    headers: { authorization: `Bearer ${CRON_SECRET}` },
  });
  expect(await openSessions()).toHaveLength(0);
});

test('payé après la suppression : arrêté, et signalé à rembourser', async ({ page, request }) => {
  const parent = await family(page);
  const session = await choose(page);
  await sure(adminClient().auth.admin.deleteUser(parent.id));
  const { subscription } = await fakeStripe.pay(session);

  expect(
    await send(request, 'checkout.session.completed', {
      id: session,
      object: 'checkout.session',
      client_reference_id: parent.id,
      subscription: subscription.id,
    }),
  ).toBe(200);
  expect(await statusOf(subscription.id)).toBe('canceled');
  expect(await waiting()).toHaveLength(0);
  expect(await refundsDue()).toHaveLength(1);
});

test('payé après la suppression, et vu d’abord par la tâche planifiée : même alerte', async ({
  page,
  request,
}) => {
  const parent = await family(page);
  const session = await choose(page);
  await sure(adminClient().auth.admin.deleteUser(parent.id));
  const { subscription } = await fakeStripe.pay(session);

  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(subscription.id)).toBe('canceled');
  expect(await refundsDue()).toHaveLength(1);
});

test('un abonné qui supprime son compte n’est pas à rembourser', async ({ page, request }) => {
  const { parent, subscription } = await subscriber(page);
  await fakeStripe.age(3600);
  await sure(adminClient().auth.admin.deleteUser(parent.id));
  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(subscription.id)).toBe('canceled');
  expect(await refundsDue()).toEqual([]);
});

test('renouvelé entre la suppression et l’arrêt : ce prélèvement est à rendre, une seule fois', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await fakeStripe.age(30 * 86_400);
  await sure(adminClient().auth.admin.deleteUser(parent.id));
  const invoice = await fakeStripe.renew(subscription.id, true);

  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(subscription.id)).toBe('canceled');
  expect(await refundsDue()).toEqual([invoice.id]);

  // Traitée, puis rejouée par Stripe : elle ne revient pas.
  await sure(
    adminClient()
      .from('billing_alerts')
      .update({ resolved_at: new Date().toISOString() })
      .eq('stripe_reference', invoice.id as string),
  );
  expect(await changed(request, subscription.id)).toBe(200);
  expect(await refundsDue()).toEqual([]);
});

for (const [when, seenBefore] of [
  ['pas encore lu', false],
  ['déjà lu inachevé', true],
] as const) {
  test(`un premier paiement validé après la suppression est à rendre (${when})`, async ({
    page,
    request,
  }) => {
    const parent = await family(page);
    const session = await choose(page);
    const { subscription } = await fakeStripe.pay(session, 'incomplete');
    await sure(adminClient().auth.admin.deleteUser(parent.id));
    if (seenBefore) {
      // L'événement est lu, mais l'arrêt attend encore.
      const { data } = await adminClient().rpc('stripe_sync_ticket');
      await sure(
        adminClient().rpc('apply_stripe_subscription', {
          p_ticket: data as number,
          p_parent_id: parent.id,
          p_subscription: {
            id: subscription.id,
            customer: subscription.customer,
            status: 'incomplete',
          },
        }),
      );
    }
    const invoice = await fakeStripe.settle(subscription.id);

    expect(await changed(request, subscription.id)).toBe(200);
    expect(await statusOf(subscription.id)).toBe('canceled');
    expect(await refundsDue()).toEqual([invoice.id]);
  });
}

test('un paiement qui aboutit après l’arrêt est à rendre aussi', async ({ page, request }) => {
  const parent = await family(page);
  const session = await choose(page);
  const { subscription } = await fakeStripe.pay(session, 'incomplete');
  await sure(adminClient().auth.admin.deleteUser(parent.id));
  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(subscription.id)).toBe('canceled');

  const invoice = await fakeStripe.settle(subscription.id, 'canceled');
  expect(await send(request, 'invoice.paid', { id: invoice.id, object: 'invoice' })).toBe(200);
  expect(await refundsDue()).toEqual([invoice.id]);
});

test('un compte que cette base n’a pas effacé n’est jamais résilié : l’équipe est prévenue', async ({
  request,
}) => {
  const customer = await fakeStripe.customer();
  const foreign = await fakeStripe.subscription({
    customer: customer.id,
    metadata: { parent_id: crypto.randomUUID() },
  });
  expect(await changed(request, foreign.id)).toBe(200);
  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(foreign.id)).toBe('active');
  expect(await alertsOn(foreign.id)).toEqual(['unlinked_subscription']);
});

test('un contrat égaré sur le client d’une autre famille part seul', async ({
  page,
  browser,
  request,
}) => {
  const { subscription: kept } = await subscriber(page);
  const visitor = await (await browser.newContext()).newPage();
  const leaving = await family(visitor);
  const stray = await fakeStripe.subscription({
    customer: kept.customer,
    metadata: { parent_id: leaving.id },
  });
  expect(await changed(request, stray.id)).toBe(200);

  // Ni la résiliation demandée par l'un…
  await visitor.goto(PAGE);
  await visitor.locator('summary', { hasText: CANCEL }).click();
  await visitor.getByRole('button', { name: CANCEL }).click();
  await expect(visitor.getByText('Votre contrat est résilié.')).toBeVisible();
  const after = (await fakeStripe.state()).subscriptions;
  expect(after.find((s) => s.id === kept.id)?.cancel_at_period_end).toBe(false);

  // … ni la suppression de son compte ne touchent à l'autre.
  await sure(adminClient().auth.admin.deleteUser(leaving.id));
  expect((await rattrapage(request)).status()).toBe(200);
  expect(await statusOf(stray.id)).toBe('canceled');
  expect(await statusOf(kept.id)).toBe('active');
  await visitor.context().close();
});

test('un abonnement sans compte nommé n’est pas résilié : l’équipe est prévenue', async ({
  request,
}) => {
  const customer = await fakeStripe.customer();
  const orphan = await fakeStripe.subscription({ customer: customer.id });
  expect(await changed(request, orphan.id)).toBe(200);
  expect(await live()).toHaveLength(1);
  const { data } = await adminClient()
    .from('billing_alerts')
    .select('kind')
    .eq('stripe_reference', orphan.id);
  expect(data).toEqual([{ kind: 'unlinked_subscription' }]);
});

// =================================================== l'accès suit ce qui est payé
const daysAgo = (days: number) => Math.floor(Date.now() / 1000) - days * 86_400;
/** L'essai du compte est fini : seul l'abonnement compte. */
const endTrial = (parentId: string) =>
  adminClient()
    .from('parents')
    .update({ created_at: new Date(daysAgo(60) * 1000).toISOString() })
    .eq('id', parentId);
/** La dernière vérification demandée par ce parent. */
async function checkAskedAt(parentId: string): Promise<string | null> {
  const { data, error } = await adminClient()
    .from('stripe_customers')
    .select('check_asked_at')
    .eq('parent_id', parentId)
    .single();
  if (error) throw error;
  return data.check_asked_at;
}
/** La minute entre deux « Vérifier » est passée. */
async function minutePassed(parentId: string) {
  const { error } = await adminClient()
    .from('stripe_customers')
    .update({ check_asked_at: new Date(Date.now() - 70_000).toISOString() })
    .eq('parent_id', parentId);
  expect(error).toBeNull();
}
/** Sans nouvelles de Stripe depuis deux jours. */
async function unheard(subscriptionId: string) {
  const old = new Date(daysAgo(2) * 1000).toISOString();
  for (const column of [{ checked_at: old }, { tried_at: old }]) {
    await sure(
      adminClient()
        .from('stripe_subscriptions')
        .update(column)
        .eq('stripe_subscription_id', subscriptionId),
    );
  }
}
/** Actif, mais l'échéance est passée depuis `days` jours et rien n'a suivi. */
async function overdue(request: APIRequestContext, subscriptionId: string, days: number) {
  await fakeStripe.renew(subscriptionId, true, daysAgo(30 + days));
  await changed(request, subscriptionId);
}
const hasAccess = async (parent: Family) => {
  const app = await parentClient(parent.email, STRONG_PASSWORD);
  const { data } = await app.rpc('access_state');
  return (data as { has_access: boolean }).has_access;
};

test('paiement refusé : un délai annoncé, puis la lecture et les exercices se ferment, puis le paiement rouvre', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);

  await fakeStripe.renew(subscription.id, false, daysAgo(5));
  await changed(request, subscription.id);
  await page.goto(PAGE);
  await expect(page.getByText('Paiement en retard')).toBeVisible();
  await expect(page.getByText("L'accès reste ouvert jusqu'au")).toBeVisible();
  expect(await hasAccess(parent)).toBe(true);

  await fakeStripe.renew(subscription.id, false, daysAgo(8));
  await changed(request, subscription.id);
  await page.goto(PAGE);
  await expect(page.getByText("n'est pas passé et l'accès est fermé")).toBeVisible();

  // L'adresse directe d'un texte mène au mur, pas à une page introuvable.
  const slug = await publishText();
  await enterChildMode(page, 'Awa');
  await page.goto(`/enfant/lire/texte/${slug}`);
  await expect(page).toHaveURL(/\/enfant\/lire$/u);
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();

  const invoice = await fakeStripe.renew(subscription.id, true, daysAgo(1));
  expect(await send(request, 'invoice.paid', { id: invoice.id, object: 'invoice' })).toBe(200);
  expect(await hasAccess(parent)).toBe(true);
  await page.goto(`/enfant/lire/texte/${slug}`);
  await expect(page).toHaveURL(new RegExp(`${slug}$`, 'u'));
});

test('résilier un contrat impayé ne promet aucun accès', async ({ page, request }) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);
  await fakeStripe.renew(subscription.id, false, daysAgo(2));
  await changed(request, subscription.id);

  await page.goto(PAGE);
  await page.locator('summary', { hasText: CANCEL }).click();
  await expect(page.getByText("votre abonnement s'arrêtera tout de suite")).toBeVisible();
  await page.getByRole('button', { name: CANCEL }).click();
  await expect(page.getByText('Votre contrat est résilié. Plus rien')).toBeVisible();
  await expect(page.getByText("Accès ouvert jusqu'au")).toHaveCount(0);
  expect(await hasAccess(parent)).toBe(false);
});

test('remboursé en entier : accès fermé, puis résiliation immédiate et nouvel achat possible', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);

  expect(
    await send(request, 'charge.refunded', await fakeStripe.refund(subscription.id, true)),
  ).toBe(200);
  expect(await hasAccess(parent)).toBe(true);

  expect(await send(request, 'charge.refunded', await fakeStripe.refund(subscription.id))).toBe(
    200,
  );
  expect(await hasAccess(parent)).toBe(false);
  expect(await alertsOn(subscription.id)).toEqual(['refunded_running']);

  await page.goto(PAGE);
  await expect(page.getByText('Votre dernier paiement a été remboursé')).toBeVisible();
  await page.locator('summary', { hasText: CANCEL }).click();
  await page.getByRole('button', { name: CANCEL }).click();
  await expect(page.getByText('Votre contrat est résilié. Plus rien')).toBeVisible();
  expect(await statusOf(subscription.id)).toBe('canceled');
  expect(await alertsOn(subscription.id)).toEqual([]);

  await fakeStripe.pay(await choose(page));
  const [bought] = await live();
  await changed(request, bought?.id as string);
  expect(await hasAccess(parent)).toBe(true);
});

test('un paiement qui ne règle aucun abonnement est ignoré', async ({ request }) => {
  const charge = { id: 'ch_seul', object: 'charge', payment_intent: 'pi_inconnu' };
  expect(await send(request, 'charge.refunded', charge)).toBe(200);
});

test('un événement perdu est rattrapé par la tâche planifiée', async ({ page, request }) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);
  await fakeStripe.change(subscription.id, { status: 'unpaid' });
  // Lu à l'instant : rien à relire.
  expect((await rattrapage(request)).status()).toBe(200);
  expect(await hasAccess(parent)).toBe(true);

  await unheard(subscription.id);
  await fakeStripe.set({ down: true });
  expect((await rattrapage(request)).status()).toBe(500);
  await fakeStripe.set({ down: false });
  await unheard(subscription.id);

  const answer = await rattrapage(request);
  expect(answer.status()).toBe(200);
  expect(await answer.json()).toMatchObject({ contracts: { done: 1, failed: 0 } });
  expect(await hasAccess(parent)).toBe(false);
});

test('trente contrats introuvables ne cachent pas une famille à relire', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);
  const other = await adminClient().auth.admin.createUser({
    email: uniqueEmail('introuvables'),
    password: STRONG_PASSWORD,
    email_confirm: true,
  });
  const ghost = `sub_fantome${Date.now()}x`;
  const { error } = await adminClient()
    .from('stripe_subscriptions')
    .insert(
      Array.from({ length: 30 }, (_, n) => ({
        stripe_subscription_id: `${ghost}${n}`,
        parent_id: other.data.user?.id as string,
        stripe_status: 'active',
        current_period_end: new Date(daysAgo(1) * 1000).toISOString(),
      })),
    );
  expect(error).toBeNull();

  await fakeStripe.change(subscription.id, { status: 'unpaid' });
  await unheard(subscription.id);
  const answer = await rattrapage(request);
  expect(await hasAccess(parent)).toBe(false);
  // Introuvable n'est pas une panne : c'est une alerte, et la file continue.
  expect(await answer.json()).toMatchObject({ contracts: { missing: 30, failed: 0 } });
  expect(await alertsOn(`${ghost}7`)).toEqual(['missing_subscription']);
  await sure(adminClient().auth.admin.deleteUser(other.data.user?.id as string));
  await sure(
    adminClient().from('stripe_cancellations').delete().like('stripe_reference', `${ghost}%`),
  );
});

test('un prorata rendu, ou un mois offert après un mois rendu, ne ferme rien', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);

  await fakeStripe.invoice(subscription.id, {
    amount: 300,
    end: daysAgo(-30),
    proration: true,
  });
  await send(request, 'charge.refunded', await fakeStripe.refund(subscription.id));
  expect(await hasAccess(parent)).toBe(true);

  // Le mois en cours rendu : fermé. Puis une période offerte la remplace : ouvert.
  await fakeStripe.invoice(subscription.id, { amount: 790, end: daysAgo(-31) });
  await send(request, 'charge.refunded', await fakeStripe.refund(subscription.id));
  expect(await hasAccess(parent)).toBe(false);
  const free = await fakeStripe.invoice(subscription.id, { amount: 0, end: daysAgo(-61) });
  await send(request, 'invoice.paid', { id: free.id, object: 'invoice' });
  expect(await hasAccess(parent)).toBe(true);
});

test('renouvellement jamais confirmé : l’écran dit vrai, et « Vérifier » rouvre', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);

  await overdue(request, subscription.id, 2);
  await page.goto(PAGE);
  await expect(page.getByText('Renouvellement à confirmer')).toBeVisible();
  await expect(page.getByText("n'est pas encore confirmé par Stripe")).toBeVisible();
  await expect(page.getByText('Prochain renouvellement')).toHaveCount(0);

  await overdue(request, subscription.id, 8);
  await page.goto(PAGE);
  await expect(page.getByText("Nous n'avons pas pu confirmer votre renouvellement")).toBeVisible();
  await expect(page.getByText('Abonnement actif')).toHaveCount(0);
  expect(await hasAccess(parent)).toBe(false);

  // Payé chez Stripe, sans que l'événement arrive.
  await fakeStripe.renew(subscription.id, true, daysAgo(8));
  await page.getByRole('button', { name: 'Vérifier' }).click();
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  expect(await hasAccess(parent)).toBe(true);
});

test('un renouvellement perdu se retrouve en ouvrant l’écran, chez le parent comme chez l’enfant', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);

  await overdue(request, subscription.id, 8);
  await fakeStripe.renew(subscription.id, true, daysAgo(8));
  await unheard(subscription.id);
  await page.goto(PAGE);
  await expect(page.getByText('Abonnement actif')).toBeVisible();
  expect(await hasAccess(parent)).toBe(true);

  await overdue(request, subscription.id, 8);
  await fakeStripe.renew(subscription.id, true, daysAgo(8));
  await unheard(subscription.id);
  await enterChildMode(page, 'Awa');
  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "S'entraîner" })).toBeVisible();
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toHaveCount(0);
});

test('l’accès se ferme pendant une série : la réponse est gardée, et aucune autre ne s’ouvre', async ({
  page,
  request,
}) => {
  const { parent, subscription } = await subscriber(page);
  await endTrial(parent.id);
  await publishExercise();
  await enterChildMode(page, 'Awa');
  await page.goto('/enfant/entrainement');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await expect(page.getByText(QUESTION)).toBeVisible();

  await fakeStripe.change(subscription.id, { status: 'unpaid' });
  await changed(request, subscription.id);
  expect(await hasAccess(parent)).toBe(false);

  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.locator('.ol-feedback')).toBeVisible();

  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();
});
