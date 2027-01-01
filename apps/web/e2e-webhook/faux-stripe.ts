import { FAUX_STRIPE } from '../playwright.webhook.config';

/** Ce que les tests lisent du faux Stripe (`faux-stripe.mjs`). */
export interface FakeSubscription {
  id: string;
  customer: string;
  status: string;
  cancel_at: number | null;
  cancel_at_period_end: boolean;
}

export interface FakeSession {
  id: string;
  status: 'open' | 'complete' | 'expired';
  customer: string | null;
  client_reference_id: string;
  request: { subscription_data?: Record<string, unknown> };
}

interface FakeState {
  customers: { id: string }[];
  sessions: FakeSession[];
  subscriptions: FakeSubscription[];
  log: string[];
}

async function control<T>(name: string, body: unknown = {}): Promise<T> {
  const response = await fetch(`${FAUX_STRIPE}/_test/${name}`, {
    method: 'POST',
    body: JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`faux Stripe, ${name} : ${await response.text()}`);
  return (await response.json()) as T;
}

export const fakeStripe = {
  reset: (price: { amount: number; currency: string; interval: string; lookupKey: string }) =>
    control('reset', { price }),
  set: (flags: {
    down?: boolean;
    portal?: boolean;
    latency?: number;
    /** L'écriture suivante a lieu, mais la réponse est illisible. */
    unclear?: 'once' | 'then-down';
  }) => control('set', flags),
  /** La prochaine lecture est prise tout de suite, et rendue après `ms`. */
  slow: (id: string, ms: number) => control('slow', { id, ms }),
  state: () => control<FakeState>('state'),
  customer: () => control<{ id: string }>('customer'),
  subscription: (fields: Record<string, unknown>) =>
    control<FakeSubscription>('subscription', fields),
  change: (id: string, fields: Record<string, unknown>) => control('change', { id, fields }),
  /** Une nouvelle période, réglée ou non. `start` : en secondes, sinon à la suite. */
  renew: (id: string, paid: boolean, start?: number) =>
    control<{ id?: string }>('renew', { id, paid, start }),
  /** Un premier paiement inachevé aboutit. Rend sa facture. */
  settle: (id: string, status = 'active') => control<{ id: string }>('settle', { id, status }),
  /** Vieillit les paiements déjà faits. */
  age: (seconds: number) => control('age', { seconds }),
  /** Une facture réglée de plus. `end` en secondes. */
  invoice: (id: string, fields: { amount: number; end: number; proration?: boolean }) =>
    control<{ id: string }>('invoice', { id, ...fields }),
  /** Rend le paiement, tel que Stripe le place dans `charge.refunded`. */
  refund: (id: string, partial = false) =>
    control<Record<string, unknown>>('refund', { id, partial }),
  pay: (session: string, status = 'active') =>
    control<{ session: FakeSession; subscription: FakeSubscription }>('pay', { session, status }),
};
