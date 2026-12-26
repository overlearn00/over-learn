/**
 * LES POINTS D'ENTRÉE DES APPLICATIONS (lot A5-S, ADR 0093).
 *
 * De faux clients qui NOTENT leurs appels : ce qui compte n'est pas seulement la
 * réponse, c'est ce qui n'a pas été touché avant elle.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@over-learn/db';
import type Stripe from 'stripe';
import {
  adminEntry,
  alignPlan,
  parseInvitation,
  parsePlan,
  parseTestFamily,
  planStates,
} from './admin-entry';
import { findFamily } from './pilotage';
import { alignPlanWithStripe, readPlanStates } from './plan-stripe';
import { inviteStaff } from './staff-invitation';
import { createTestFamily } from './test-family';

type Answer = { data: unknown; error: unknown };
const ok = (data: unknown = null): Answer => ({ data, error: null });
const ko = (error: object): Answer => ({ data: null, error });

/** Une session : ce que l'authentification dit du jeton, puis chaque fonction de la base. */
function session(calls: string[], options: { user?: Answer; rpc?: Record<string, Answer> } = {}) {
  return {
    auth: {
      getUser: async () => {
        calls.push('getUser');
        return options.user ?? ok({ user: { id: 'admin-1' } });
      },
    },
    rpc: async (name: string) => {
      calls.push(name);
      return options.rpc?.[name] ?? ok(true);
    },
  } as unknown as SupabaseClient;
}

/** Le client de service, dont la seule création est déjà notée. */
function service(calls: string[], answers: Record<string, Answer> = {}) {
  const act = (name: string, fallback: Answer) => async () => {
    calls.push(name);
    return answers[name] ?? fallback;
  };
  return () => {
    calls.push('serviceKey');
    return {
      auth: {
        admin: {
          inviteUserByEmail: act('inviteUserByEmail', ok({ user: { id: 'new' } })),
          createUser: act('createUser', ok({ user: { id: 'new' } })),
          deleteUser: act('deleteUser', ok()),
        },
      },
    } as unknown as SupabaseClient;
  };
}

function post(body: unknown, headers: Record<string, string> = { authorization: 'Bearer jeton' }) {
  return new Request('http://site.test/api/admin/invitation', {
    method: 'POST',
    headers,
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
}

const INVITATION = { email: 'aida@exemple.test', role: 'editor' };
const FAMILY = {
  display_name: 'Famille',
  email: 'famille@exemple.test',
  password: ' une phrase secrète ',
  pin: '4812',
  children: [{ first_name: 'Nina', level_code: '4e' }],
};

/** Le point d'entrée des invitations, avec de faux clients. */
function invitation(calls: string[], client = session(calls)) {
  return adminEntry(
    parseInvitation,
    (admin, input) => inviteStaff(admin, input, service(calls)),
    () => client,
  );
}

async function read(response: Response) {
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.equal(response.headers.get('access-control-allow-origin'), null);
  return [response.status, await response.json()] as const;
}

// ---------------------------------------------------------------------- accès
test('sans en-tête d’autorisation, rien n’est interrogé, cookie ou pas', async () => {
  for (const headers of [
    {},
    { cookie: 'sb-projet-auth-token=jeton' },
    { authorization: 'jeton' },
    { authorization: 'Basic jeton' },
    { authorization: 'Bearer ' },
    { authorization: 'Bearer a b' },
    { authorization: `Bearer ${'a'.repeat(9000)}` },
  ]) {
    const calls: string[] = [];
    const response = await invitation(calls)(post(INVITATION, headers as Record<string, string>));
    assert.deepEqual(await read(response), [401, { error: 'error.OL004' }]);
    assert.deepEqual(calls, []);
  }
});

test('un jeton refusé par l’authentification s’arrête là', async () => {
  for (const user of [ko({ status: 403, code: 'bad_jwt' }), ok({ user: null })]) {
    const calls: string[] = [];
    const response = await invitation(calls, session(calls, { user }))(post(INVITATION));
    assert.deepEqual(await read(response), [401, { error: 'error.OL004' }]);
    assert.deepEqual(calls, ['getUser']);
  }
});

test('une authentification en panne n’est pas une session refusée', async () => {
  for (const status of [undefined, 0, 429, 503]) {
    const calls: string[] = [];
    const client = session(calls, { user: ko({ status }) });
    assert.deepEqual(await read(await invitation(calls, client)(post(INVITATION))), [
      502,
      { error: 'error.generic' },
    ]);
    assert.deepEqual(calls, ['getUser']);
  }
});

test('tout ce que la base ne dit pas administrateur est refusé avant les clés', async () => {
  // `is_staff` rend faux pour un parent, un autre rôle, et une session aal1.
  for (const answer of [ok(false), ok(null), ok('true')]) {
    const calls: string[] = [];
    const client = session(calls, { rpc: { is_staff: answer } });
    assert.deepEqual(await read(await invitation(calls, client)(post(INVITATION))), [
      403,
      { error: 'error.OL032' },
    ]);
    assert.deepEqual(calls, ['getUser', 'is_staff']);
  }

  const calls: string[] = [];
  const client = session(calls, { rpc: { is_staff: ko({ code: '57014' }) } });
  assert.equal((await invitation(calls, client)(post(INVITATION))).status, 502);
  assert.deepEqual(calls, ['getUser', 'is_staff']);
});

test('un corps illisible, trop long ou incomplet ne touche aucune clé', async () => {
  for (const body of [
    '',
    '{',
    '[]',
    'null',
    '"texte"',
    { ...INVITATION, note: 'x'.repeat(5000) },
    { email: 'aida@exemple.test' },
    { ...INVITATION, role: 'owner' },
    { ...INVITATION, role: ['admin'] },
    { ...INVITATION, email: 'aida' },
    { ...INVITATION, email: `${'a'.repeat(250)}@x.test` },
    { ...INVITATION, email: 12 },
  ]) {
    const calls: string[] = [];
    const response = await invitation(calls)(post(body));
    assert.equal(response.status, 400, JSON.stringify(body).slice(0, 80));
    assert.deepEqual(calls, ['getUser', 'is_staff']);
  }
});

test('une exception devient un refus sans détail, et son message n’est pas journalisé', async (t) => {
  const log = t.mock.method(console, 'error', () => undefined);
  const entry = adminEntry(
    parseInvitation,
    () => Promise.reject(new Error('aida@exemple.test est refusée')),
    () => session([]),
  );
  assert.deepEqual(await read(await entry(post(INVITATION))), [502, { error: 'error.generic' }]);
  assert.equal(JSON.stringify(log.mock.calls[0]?.arguments).includes('aida'), false);
});

// ----------------------------------------------------------------- invitation
test('une invitation : la clé crée le compte, l’administrateur donne le rôle', async () => {
  const calls: string[] = [];
  assert.deepEqual(await read(await invitation(calls)(post(INVITATION))), [
    200,
    { ok: 'admin.team.invited' },
  ]);
  assert.deepEqual(calls, [
    'getUser',
    'is_staff',
    'serviceKey',
    'inviteUserByEmail',
    'grant_staff_role',
  ]);
});

test('une adresse déjà connue reçoit seulement le rôle, autant de fois qu’on insiste', async () => {
  const input = { email: 'aida@exemple.test', role: 'editor' as const };
  const known = { inviteUserByEmail: ko({ code: 'email_exists' }) };
  for (let tap = 0; tap < 2; tap += 1) {
    const calls: string[] = [];
    assert.deepEqual(await inviteStaff(session(calls), input, service(calls, known)), {
      ok: 'admin.team.granted',
    });
    assert.equal(calls.at(-1), 'grant_staff_role');
  }
});

test('une invitation refusée ne donne aucun rôle, et un rôle refusé se dit', async () => {
  const input = { email: 'aida@exemple.test', role: 'editor' as const };
  const calls: string[] = [];
  const limited = { inviteUserByEmail: ko({ code: 'over_email_send_rate_limit' }) };
  assert.deepEqual(await inviteStaff(session(calls), input, service(calls, limited)), {
    error: 'auth.error.rateLimit',
    status: 502,
  });
  assert.equal(calls.includes('grant_staff_role'), false);

  const last = session([], { rpc: { grant_staff_role: ko({ code: '23001' }) } });
  assert.deepEqual(await inviteStaff(last, input, service([])), {
    error: 'error.lastAdmin',
    status: 409,
  });
});

// ------------------------------------------------------------ famille de test
const family = () => {
  const parsed = parseTestFamily(FAMILY);
  assert.ok('displayName' in parsed);
  return parsed;
};

test('une famille : l’adresse est vérifiée avant que la clé ne serve', async () => {
  const calls: string[] = [];
  assert.deepEqual(await createTestFamily(session(calls), family(), service(calls)), {
    ok: 'admin.simulation.created',
  });
  assert.deepEqual(calls, [
    'test_account_email_allowed',
    'serviceKey',
    'createUser',
    'setup_test_family',
  ]);

  for (const [answer, error] of [
    [ok(false), 'error.OL055'],
    [ko({ code: 'OL054' }), 'error.OL054'],
  ] as const) {
    const refused: string[] = [];
    const client = session(refused, { rpc: { test_account_email_allowed: answer } });
    const outcome = await createTestFamily(client, family(), service(refused));
    assert.equal('error' in outcome && outcome.error, error);
    assert.deepEqual(refused, ['test_account_email_allowed']);
  }
});

test('une préparation ratée supprime le compte, et reste un échec si le ménage rate', async (t) => {
  const log = t.mock.method(console, 'error', () => undefined);
  for (const deleteUser of [ok(), ko({ code: 'unexpected_failure' })]) {
    const calls: string[] = [];
    const client = session(calls, { rpc: { setup_test_family: ko({ code: 'OL056' }) } });
    assert.deepEqual(await createTestFamily(client, family(), service(calls, { deleteUser })), {
      error: 'error.OL056',
      status: 409,
    });
    assert.equal(calls.at(-1), 'deleteUser');
  }
  // Un seul ménage a raté. Son compte est nommé par son identifiant, rien d'autre.
  assert.deepEqual(
    log.mock.calls.map((call) => call.arguments),
    [['[famille-test] compte vide non supprimé', 'new', 'unexpected_failure']],
  );
});

test('une adresse prise ne prépare rien et ne supprime rien', async () => {
  const calls: string[] = [];
  const taken = { createUser: ko({ code: 'email_exists' }) };
  assert.deepEqual(await createTestFamily(session(calls), family(), service(calls, taken)), {
    error: 'admin.simulation.emailTaken',
    status: 409,
  });
  assert.deepEqual(calls, ['test_account_email_allowed', 'serviceKey', 'createUser']);
});

test('la famille est lue strictement, et le mot de passe n’est pas retouché', () => {
  assert.equal(family().password, FAMILY.password);
  const child = FAMILY.children[0];
  for (const change of [
    { display_name: ' ' },
    { display_name: 'x'.repeat(81) },
    { email: 'famille' },
    { password: '' },
    { password: 'é'.repeat(37) },
    { pin: '123' },
    { pin: 4812 },
    { pin: '12a4' },
    { children: [] },
    { children: 'Nina' },
    { children: [child, child, child, child] },
    { children: [child, null] },
    { children: [{ first_name: 'Nina' }] },
  ]) {
    const parsed = parseTestFamily({ ...FAMILY, ...change });
    assert.ok('error' in parsed && parsed.status === 400, JSON.stringify(change));
  }
});

// ------------------------------------------------------------------- formules
const PLAN = {
  id: 'p1',
  code: 'famille-mois',
  name: { fr: 'Famille' },
  features: {},
  amount_cents: 990,
  currency: 'EUR',
  billing_interval: 'month',
  trial_days: 0,
  is_active: true,
  is_demo: false,
  sort_order: 0,
  stripe_lookup_key: 'famille_mois',
  stripe_price_id: null as string | null,
};

/** Une table `plans` d'une ligne ; `writes` reçoit ce qu'on y écrit. */
function planTable(row: typeof PLAN | null, writes: object[], refused = false) {
  return {
    from: () => ({
      select: () => ({ eq: () => ({ maybeSingle: async () => ok(row) }) }),
      update: (values: object) => ({
        eq: () => ({
          select: async () => {
            writes.push(values);
            return ok(refused ? [] : [{ code: PLAN.code }]);
          },
        }),
      }),
    }),
  } as unknown as SupabaseClient;
}

/** Un Stripe qui respecte la clé d'idempotence, comme le vrai. */
function fakeStripe() {
  const prices: { id: string; active: boolean; unit_amount: number }[] = [];
  const byKey = new Map<string, (typeof prices)[number]>();
  const active = () =>
    prices
      .filter((price) => price.active)
      .map((price) => ({
        ...price,
        currency: 'eur',
        recurring: { interval: 'month' },
        product: 'ol_plan_famille_mois',
      }));
  const stripe = {
    products: {
      retrieve: async () => Promise.reject(new Error('absent')),
      update: async () => ({}),
      create: async () => ({}),
    },
    prices: {
      list: async () => ({ data: active().slice(0, 1) }),
      create: async (
        params: { unit_amount: number },
        { idempotencyKey }: { idempotencyKey: string },
      ) => {
        const known = byKey.get(idempotencyKey);
        if (known) return known;
        const price = {
          id: `price_${prices.length + 1}`,
          active: true,
          unit_amount: params.unit_amount,
        };
        prices.push(price);
        byKey.set(idempotencyKey, price);
        return price;
      },
      update: async (id: string) => {
        const price = prices.find((one) => one.id === id);
        if (price) price.active = false;
        return price;
      },
    },
  };
  return { prices, client: () => stripe as unknown as Stripe };
}

test('le montant vient de la base, jamais du corps', async () => {
  assert.deepEqual(parsePlan({ code: 'famille-mois', amount_cents: 1 }), { code: 'famille-mois' });
  for (const code of ['', 'Famille', 'a b', 12, undefined]) {
    assert.ok('error' in parsePlan({ code }));
  }

  const { prices, client } = fakeStripe();
  const writes: object[] = [];
  assert.equal(
    await alignPlanWithStripe(planTable(PLAN, writes), 'famille-mois', client),
    'admin.plans.stripe.synced',
  );
  assert.deepEqual(prices, [{ id: 'price_1', active: true, unit_amount: 990 }]);
  assert.deepEqual(writes, [{ stripe_price_id: 'price_1' }]);
});

test('deux alignements en même temps laissent un seul prix', async () => {
  const { prices, client } = fakeStripe();
  const writes: object[] = [];
  const table = planTable(PLAN, writes);
  await Promise.all([
    alignPlanWithStripe(table, 'famille-mois', client),
    alignPlanWithStripe(table, 'famille-mois', client),
  ]);
  assert.equal(prices.length, 1);
  assert.deepEqual(writes, [{ stripe_price_id: 'price_1' }, { stripe_price_id: 'price_1' }]);
});

test('revenir à un ancien montant crée un nouveau prix, et un seul reste actif', async () => {
  const { prices, client } = fakeStripe();
  let known: string | null = null;
  for (const amount of [990, 1290, 990]) {
    const row = { ...PLAN, amount_cents: amount, stripe_price_id: known };
    await alignPlanWithStripe(planTable(row, []), 'famille-mois', client);
    known = prices.at(-1)?.id ?? null;
  }
  assert.deepEqual(
    prices.map((price) => [price.unit_amount, price.active]),
    [
      [990, false],
      [1290, false],
      [990, true],
    ],
  );
});

test('un prix que la formule n’a pas pu enregistrer n’est pas « synchronisé »', async () => {
  assert.equal(
    await alignPlanWithStripe(planTable(PLAN, [], true), 'famille-mois', fakeStripe().client),
    'admin.plans.stripe.failed',
  );
});

test('ne pas avoir aligné est un refus pour l’application', async () => {
  const client = planTable(null, []);
  const answer = (key: Awaited<ReturnType<typeof alignPlanWithStripe>>) =>
    alignPlan(client, { code: 'famille-mois' }, async () => key);

  assert.deepEqual(await answer('admin.plans.stripe.unchanged'), {
    ok: 'admin.plans.stripe.unchanged',
  });
  assert.deepEqual(await answer('admin.plans.stripe.skipped'), {
    error: 'admin.plans.stripe.skipped',
    status: 409,
  });
  assert.deepEqual(await answer('admin.plans.stripe.failed'), {
    error: 'admin.plans.stripe.failed',
    status: 502,
  });

  // Ni Stripe configuré, ni formule de ce code : rien n'est tenté.
  assert.equal(await alignPlanWithStripe(client, 'x', () => null), 'admin.plans.stripe.skipped');
  assert.equal(
    await alignPlanWithStripe(client, 'x', fakeStripe().client),
    'admin.plans.stripe.skipped',
  );
});

// ---------------------------------------------------------- état des formules
/** Une session qui sait aussi lire `plans`, et note qu'on l'a lue. */
function planReader(calls: string[], answer: Answer, rpc: Record<string, Answer> = {}) {
  const ordered = { order: () => ({ order: async () => answer }) };
  return {
    ...session(calls, { rpc }),
    from: (name: string) => {
      calls.push(name);
      return { select: () => ordered };
    },
  } as unknown as SupabaseClient;
}

/** Un Stripe où l'on ne peut QUE lire : toute écriture ferait échouer l'épreuve. */
function readOnlyStripe(calls: string[], prices: Record<string, object | Error>) {
  return () => {
    calls.push('stripeKey');
    return {
      prices: {
        list: async ({ lookup_keys: [key] }: { lookup_keys: [string] }) => {
          const price = prices[key];
          if (price instanceof Error) throw price;
          return { data: price ? [price] : [] };
        },
      },
    } as unknown as Stripe;
  };
}

const MONTHLY = { currency: 'eur', recurring: { interval: 'month', interval_count: 1 } };
const ROWS = [
  { ...PLAN, code: 'juste', stripe_lookup_key: 'juste', stripe_price_id: 'price_1' },
  { ...PLAN, code: 'autre-montant', stripe_lookup_key: 'autre', stripe_price_id: 'price_2' },
  { ...PLAN, code: 'sans-prix', stripe_lookup_key: 'absent' },
  { ...PLAN, code: 'en-panne', stripe_lookup_key: 'panne', stripe_price_id: 'price_3' },
  { ...PLAN, code: 'sans-montant', amount_cents: null },
  { ...PLAN, code: 'sans-cle', stripe_lookup_key: null },
];
const PRICES = {
  juste: { id: 'price_1', unit_amount: 990, ...MONTHLY },
  autre: { id: 'price_2', unit_amount: 1290, ...MONTHLY },
  panne: new Error('Stripe ne répond pas'),
};

function statesEntry(calls: string[], client: SupabaseClient) {
  return adminEntry(
    () => ({}),
    (admin) =>
      planStates(
        admin,
        () => true,
        (plans) => readPlanStates(plans, readOnlyStripe(calls, PRICES)),
      ),
    () => client,
  );
}

test('l’état des formules : les états et rien d’autre, le doute n’est jamais « synchronisé »', async () => {
  const calls: string[] = [];
  const response = await statesEntry(calls, planReader(calls, ok(ROWS)))(post({}));
  assert.deepEqual(await read(response), [
    200,
    {
      stripe: true,
      plans: {
        juste: 'synced',
        'autre-montant': 'unsynced',
        'sans-prix': 'unsynced',
        'en-panne': 'unsynced',
        'sans-montant': null,
        'sans-cle': null,
      },
    },
  ]);
  assert.deepEqual(calls, ['getUser', 'is_staff', 'plans', 'stripeKey']);
});

test('l’état des formules : ni la base ni Stripe ne sont lus pour un non-administrateur', async () => {
  const calls: string[] = [];
  const client = planReader(calls, ok(ROWS), { is_staff: ok(false) });
  assert.deepEqual(await read(await statesEntry(calls, client)(post({}))), [
    403,
    { error: 'error.OL032' },
  ]);
  assert.deepEqual(calls, ['getUser', 'is_staff']);
});

test('l’état des formules : une lecture ratée n’est pas « aucune formule »', async () => {
  const calls: string[] = [];
  const client = planReader(calls, ko({ code: '57014' }));
  assert.deepEqual(await read(await statesEntry(calls, client)(post({}))), [
    502,
    { error: 'error.generic' },
  ]);
  assert.equal(calls.includes('stripeKey'), false);
});

test('sans Stripe, seule une formule sans prix enregistré est « non synchronisée »', async () => {
  const answer = await planStates(
    planReader([], ok(ROWS)),
    () => false,
    (plans) => readPlanStates(plans, () => null),
  );
  assert.deepEqual(answer, {
    data: {
      stripe: false,
      plans: {
        juste: null,
        'autre-montant': null,
        'sans-prix': 'unsynced',
        'en-panne': null,
        'sans-montant': null,
        'sans-cle': null,
      },
    },
  });
});

// ------------------------------------------------------- recherche de famille
test('une recherche de famille ratée n’est pas « aucun compte »', async () => {
  const search = (find_family: Answer) =>
    findFamily(session([], { rpc: { find_family } }), 'parent@exemple.test');

  assert.deepEqual(await search(ok(null)), { family: null, errorKey: null });
  for (const [code, errorKey] of [
    ['57014', 'error.generic'],
    ['OL032', 'error.OL032'],
  ] as const) {
    assert.deepEqual(await search(ko({ code })), { family: null, errorKey });
  }
  const found = await search(ok({ parent_id: 'p1', subscription_status: 'none', children: null }));
  assert.equal(found.family?.parentId, 'p1');
  assert.deepEqual([found.family?.children, found.errorKey], [[], null]);
});
