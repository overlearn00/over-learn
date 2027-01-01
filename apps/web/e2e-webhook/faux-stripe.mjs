/**
 * UN FAUX STRIPE, pour les tests du paiement.
 *
 * Il garde un état, comme le vrai : un client, ses sessions, ses abonnements. Un bouchon
 * qui répondrait toujours la même chose ne dirait rien de deux onglets ouverts, ni d'un
 * abonnement qui change entre deux lectures.
 *
 * Il ne reproduit que ce que le site emploie, d'après la documentation de Stripe. Ce
 * qu'il ne prouve pas : le vrai paiement, et la configuration du vrai compte.
 *
 * `/_test/*` le pilote. Il n'écoute que sur cette machine.
 */
import { createServer } from 'node:http';

const PORT = Number(process.env.FAUX_STRIPE_PORT ?? 3002);
const DAY = 86_400;
const now = () => Math.floor(Date.now() / 1000);

let state;
function reset() {
  state = {
    down: false,
    portal: true,
    /** Durée de chaque réponse : de quoi faire se croiser deux demandes. */
    latency: 20,
    /** La prochaine écriture a lieu, mais sa réponse est illisible ; puis panne, ou non. */
    unclear: null,
    price: { amount: 0, currency: 'eur', interval: 'month', lookupKey: '' },
    customers: new Map(),
    sessions: new Map(),
    subscriptions: new Map(),
    /** Les factures PAYÉES, de la plus récente à la plus ancienne. */
    invoices: [],
    /** Abonnement -> durée : sa prochaine lecture est prise maintenant, rendue plus tard. */
    slow: new Map(),
    /** Chaque écriture reçue, dans l'ordre. */
    log: [],
  };
}
reset();

let serial = 0;
const id = (prefix) => `${prefix}_${Date.now().toString(36)}${(serial += 1)}`;
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const price = () => ({
  id: 'price_test',
  object: 'price',
  active: true,
  unit_amount: state.price.amount,
  currency: state.price.currency,
  lookup_key: state.price.lookupKey,
  metadata: {},
  recurring: { interval: state.price.interval, interval_count: 1 },
});

function makeSubscription(fields) {
  const created = fields.created ?? now();
  const subscription = {
    id: fields.id ?? id('sub'),
    object: 'subscription',
    customer: fields.customer,
    status: fields.status ?? 'active',
    created,
    cancel_at: fields.cancel_at ?? null,
    cancel_at_period_end: false,
    canceled_at: null,
    ended_at: null,
    trial_end: null,
    metadata: fields.metadata ?? {},
    items: {
      object: 'list',
      data: [
        {
          id: id('si'),
          object: 'subscription_item',
          quantity: 1,
          price: price(),
          current_period_start: created,
          current_period_end: fields.period_end ?? created + 30 * DAY,
        },
      ],
    },
  };
  state.subscriptions.set(subscription.id, subscription);
  // Actif : la période en cours est payée. En retard : seulement la précédente.
  const item = subscription.items.data[0];
  if (subscription.status === 'active') makeInvoice(subscription, item.current_period_end);
  if (['past_due', 'unpaid'].includes(subscription.status)) makeInvoice(subscription, created);
  return subscription;
}

const lastInvoice = (subscription) =>
  state.invoices.find((one) => one.parent.subscription_details.subscription === subscription);

function makeInvoice(subscription, end) {
  const invoice = {
    id: id('in'),
    object: 'invoice',
    status: 'paid',
    status_transitions: { paid_at: now() },
    amount_paid: subscription.items.data[0].price.unit_amount,
    parent: {
      type: 'subscription_details',
      subscription_details: { subscription: subscription.id },
    },
    lines: list([
      {
        object: 'line_item',
        parent: {
          type: 'subscription_item_details',
          subscription_item_details: { proration: false, subscription: subscription.id },
        },
        period: { start: end - 30 * DAY, end },
      },
    ]),
    intent: id('pi'),
    charge: { id: id('ch'), object: 'charge', refunded: false },
  };
  invoice.charge.payment_intent = invoice.intent;
  state.invoices.unshift(invoice);
  return invoice;
}

class StripeError extends Error {
  constructor(status, code, message) {
    super(message);
    Object.assign(this, { status, code });
  }
}
const missing = (what) => new StripeError(404, 'resource_missing', `No such ${what}`);
const find = (map, key, what) => {
  const found = map.get(key);
  if (!found) throw missing(what);
  return found;
};
const list = (data) => ({ object: 'list', has_more: false, data });

/** `a[b][c]=1` -> { a: { b: { c: '1' } } } */
function parseForm(text) {
  const out = {};
  for (const [name, value] of new URLSearchParams(text)) {
    const path = name.replaceAll(']', '').split('[');
    let node = out;
    while (path.length > 1) node = node[path.shift()] ??= {};
    node[path[0]] = value;
  }
  return out;
}

async function stripe(method, path, query, body) {
  const [, resource, key, verb] =
    /^\/v1\/(.+?)(?:\/((?:cus|cs|sub|in|pi)_[^/]+))?(?:\/(\w+))?$/.exec(path) ?? [];

  if (resource === 'prices') {
    return list(query.get('lookup_keys[0]') === state.price.lookupKey ? [price()] : []);
  }

  if (resource === 'customers') {
    if (method === 'POST' && !key) {
      const customer = {
        id: id('cus'),
        object: 'customer',
        email: body.email,
        metadata: body.metadata,
      };
      state.customers.set(customer.id, customer);
      return customer;
    }
    const customer = find(state.customers, key, 'customer');
    if (method === 'DELETE') state.customers.delete(key);
    return customer;
  }

  if (path.startsWith('/v1/checkout/sessions')) {
    if (!key && method === 'POST') {
      if (body.customer) find(state.customers, body.customer, 'customer');
      const session = {
        id: id('cs_test'),
        object: 'checkout.session',
        status: 'open',
        customer: body.customer ?? null,
        client_reference_id: body.client_reference_id,
        metadata: body.metadata,
        subscription: null,
        success_url: body.success_url,
        request: body,
      };
      session.url = `http://127.0.0.1:${PORT}/payer/${session.id}`;
      state.sessions.set(session.id, session);
      return session;
    }
    if (!key) {
      find(state.customers, query.get('customer'), 'customer');
      return list(
        [...state.sessions.values()].filter(
          (s) => s.customer === query.get('customer') && s.status === query.get('status'),
        ),
      );
    }
    const session = find(state.sessions, key, 'checkout.session');
    if (verb === 'expire') {
      if (session.status !== 'open') {
        throw new StripeError(
          400,
          null,
          'Only Checkout Sessions with a status in ["open"] can be expired.',
        );
      }
      session.status = 'expired';
    }
    return session;
  }

  if (resource === 'subscriptions') {
    if (!key) {
      find(state.customers, query.get('customer'), 'customer');
      return list(
        [...state.subscriptions.values()].filter((s) => s.customer === query.get('customer')),
      );
    }
    const subscription = find(state.subscriptions, key, 'subscription');
    if (method === 'DELETE') {
      if (subscription.status === 'canceled') throw missing('subscription');
      Object.assign(subscription, { status: 'canceled', canceled_at: now(), ended_at: now() });
    }
    if (method === 'POST') {
      if (subscription.status === 'canceled') throw missing('subscription');
      if (body.cancel_at_period_end !== undefined) {
        const ending = body.cancel_at_period_end === 'true';
        subscription.cancel_at_period_end = ending;
        subscription.cancel_at = ending ? subscription.items.data[0].current_period_end : null;
      }
      if (body.cancel_at === '') subscription.cancel_at = null;
    }
    return subscription;
  }

  if (resource === 'invoices') {
    if (key) {
      const invoice = state.invoices.find((one) => one.id === key);
      if (!invoice) throw missing('invoice');
      return invoice;
    }
    return list(
      state.invoices.filter(
        (one) => one.parent.subscription_details.subscription === query.get('subscription'),
      ),
    );
  }

  if (resource === 'invoice_payments') {
    const asked = query.get('invoice') ?? query.get('payment[payment_intent]');
    return list(
      state.invoices
        .filter((one) => one.id === asked || one.intent === asked)
        .map((one) => ({
          id: id('inpay'),
          object: 'invoice_payment',
          status: 'paid',
          invoice: one.id,
          payment: { type: 'payment_intent', payment_intent: one.intent },
        })),
    );
  }

  if (resource === 'payment_intents') {
    const invoice = state.invoices.find((one) => one.intent === key);
    if (!invoice) throw missing('payment_intent');
    return { id: key, object: 'payment_intent', latest_charge: invoice.charge };
  }

  if (path === '/v1/billing_portal/sessions') {
    if (!state.portal) throw new StripeError(400, null, 'No configuration provided');
    return {
      id: id('bps'),
      object: 'billing_portal.session',
      url: `http://127.0.0.1:${PORT}/portail`,
    };
  }

  throw new StripeError(404, null, `Unrecognized request URL (${method}: ${path})`);
}

function control(path, body) {
  switch (path) {
    case '/_test/reset':
      reset();
      state.price = body.price;
      return {};
    case '/_test/set':
      if (body.down !== undefined) state.down = body.down;
      if (body.portal !== undefined) state.portal = body.portal;
      if (body.latency !== undefined) state.latency = body.latency;
      if (body.unclear !== undefined) state.unclear = body.unclear;
      return {};
    case '/_test/slow':
      state.slow.set(body.id, body.ms);
      return {};
    case '/_test/customer': {
      const customer = { id: id('cus'), object: 'customer', metadata: {} };
      state.customers.set(customer.id, customer);
      return customer;
    }
    case '/_test/subscription':
      return makeSubscription(body);
    case '/_test/change':
      return Object.assign(find(state.subscriptions, body.id, 'subscription'), body.fields);
    // Une nouvelle période : la facture part. `paid` : elle est réglée.
    case '/_test/renew': {
      const subscription = find(state.subscriptions, body.id, 'subscription');
      const item = subscription.items.data[0];
      item.current_period_start = body.start ?? item.current_period_end;
      // La période d'avant s'arrête là, et elle était réglée.
      const last = lastInvoice(body.id);
      if (last) last.lines.data[0].period.end = item.current_period_start;
      item.current_period_end = item.current_period_start + 30 * DAY;
      subscription.status = body.paid ? 'active' : 'past_due';
      return body.paid ? makeInvoice(subscription, item.current_period_end) : {};
    }
    // Un premier paiement qui aboutit enfin.
    case '/_test/settle': {
      const subscription = find(state.subscriptions, body.id, 'subscription');
      subscription.status = body.status ?? 'active';
      return makeInvoice(subscription, subscription.items.data[0].current_period_end);
    }
    // Les paiements déjà faits datent d'il y a longtemps.
    case '/_test/age':
      for (const invoice of state.invoices) invoice.status_transitions.paid_at -= body.seconds;
      return {};
    // Une facture réglée de plus : un prorata, ou une période offerte.
    case '/_test/invoice': {
      const subscription = find(state.subscriptions, body.id, 'subscription');
      const invoice = makeInvoice(subscription, body.end);
      invoice.amount_paid = body.amount;
      invoice.lines.data[0].parent.subscription_item_details.proration = body.proration ?? false;
      return invoice;
    }
    // Rendre le dernier paiement, en entier ou en partie.
    case '/_test/refund': {
      const invoice = lastInvoice(body.id);
      invoice.charge.refunded = !body.partial;
      return invoice.charge;
    }
    case '/_test/pay': {
      const session = find(state.sessions, body.session, 'checkout.session');
      if (session.status !== 'open') throw new StripeError(400, null, `Session ${session.status}`);
      const customer = session.customer ?? id('cus');
      state.customers.set(
        customer,
        state.customers.get(customer) ?? { id: customer, object: 'customer' },
      );
      const subscription = makeSubscription({
        customer,
        status: body.status ?? 'active',
        metadata: session.request.subscription_data?.metadata,
      });
      Object.assign(session, { status: 'complete', customer, subscription: subscription.id });
      return { session, subscription };
    }
    case '/_test/state':
      return {
        customers: [...state.customers.values()],
        sessions: [...state.sessions.values()],
        subscriptions: [...state.subscriptions.values()],
        log: state.log,
      };
    default:
      throw missing('control');
  }
}

createServer(async (request, response) => {
  const url = new URL(request.url, `http://127.0.0.1:${PORT}`);
  let text = '';
  for await (const chunk of request) text += chunk;

  const json = (status, value) => {
    response.writeHead(status, { 'content-type': 'application/json' });
    response.end(JSON.stringify(value));
  };

  try {
    if (url.pathname.startsWith('/_test/')) {
      return json(200, control(url.pathname, text ? JSON.parse(text) : {}));
    }
    if (!url.pathname.startsWith('/v1/')) {
      response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
      return response.end('<title>Faux Stripe</title><h1>Faux Stripe</h1>');
    }
    if (state.down) return json(503, { error: { type: 'api_error', message: 'down' } });
    if (request.method !== 'GET') state.log.push(`${request.method} ${url.pathname}`);

    // L'état est lu MAINTENANT, et rendu plus tard si on l'a demandé.
    const answer = structuredClone(
      await stripe(request.method, url.pathname, url.searchParams, parseForm(text)),
    );
    const delay = state.slow.get(url.pathname.split('/').pop());
    if (delay && request.method === 'GET') {
      state.slow.delete(answer.id);
      await wait(delay);
    } else {
      await wait(state.latency);
    }
    if (state.unclear && request.method !== 'GET' && answer.object === 'subscription') {
      answer.status = null;
      state.down = state.unclear === 'then-down';
      state.unclear = null;
    }
    return json(200, answer);
  } catch (cause) {
    if (!cause.status) console.error(cause);
    return json(cause.status ?? 500, {
      error: {
        type: 'invalid_request_error',
        code: cause.code ?? undefined,
        message: cause.message,
      },
    });
  }
}).listen(PORT, '127.0.0.1');
