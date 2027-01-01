import { createHmac } from 'node:crypto';
import { expect, test } from '@playwright/test';
import { adminClient } from '../e2e/helpers';
import { WEBHOOK_SECRET } from '../playwright.webhook.config';

/**
 * Le webhook Stripe, éprouvé là où il fait mal.
 *
 * Les trois défauts relevés à l'audit se testent ici : une signature absente
 * ou fausse, et surtout une écriture qui échoue — l'événement ne doit PAS être
 * marqué traité, sans quoi Stripe ne le rejouerait jamais et le paiement
 * serait perdu pour de bon.
 */

const PATH = '/api/stripe/webhook';

/** Signature Stripe : HMAC-SHA256 de `timestamp.corps`, vérifiable hors ligne. */
function sign(body: string, secret: string, timestamp = Math.floor(Date.now() / 1000)): string {
  const signature = createHmac('sha256', secret).update(`${timestamp}.${body}`).digest('hex');
  return `t=${timestamp},v1=${signature}`;
}

function event(id: string): string {
  return JSON.stringify({
    id,
    object: 'event',
    type: 'customer.subscription.updated',
    data: {
      object: {
        id: 'sub_audit_test',
        object: 'subscription',
        status: 'active',
        metadata: { parent_id: '00000000-0000-4000-8000-000000000001' },
        items: { data: [] },
      },
    },
  });
}

test('une requête sans signature est refusée', async ({ request }) => {
  const response = await request.post(PATH, {
    headers: { 'content-type': 'application/json' },
    data: event('evt_sans_signature'),
  });

  expect(response.status()).toBe(400);
});

test('une signature forgée est refusée', async ({ request }) => {
  const body = event('evt_signature_fausse');

  const response = await request.post(PATH, {
    headers: {
      'content-type': 'application/json',
      'stripe-signature': sign(body, 'whsec_ce_nest_pas_le_bon_secret'),
    },
    data: body,
  });

  expect(response.status()).toBe(400);

  const { data } = await adminClient()
    .from('stripe_events')
    .select('id')
    .eq('id', 'evt_signature_fausse');

  expect(data ?? []).toHaveLength(0);
});

/**
 * Le cœur de la correction.
 *
 * La signature est valide, mais l'appel à Stripe échoue (le faux Stripe ne connaît
 * pas cet abonnement). Avant, l'événement était enregistré AVANT le travail :
 * Stripe recevait une quittance, ne rejouait jamais, et l'abonnement n'était
 * jamais écrit. Un client payait sans jamais obtenir l'accès.
 */
test("un échec en cours de traitement rend 500 et n'enregistre pas l'événement", async ({
  request,
}) => {
  const id = `evt_echec_${Date.now()}`;
  const body = event(id);

  const response = await request.post(PATH, {
    headers: {
      'content-type': 'application/json',
      'stripe-signature': sign(body, WEBHOOK_SECRET),
    },
    data: body,
  });

  // 500 : Stripe rejouera.
  expect(response.status()).toBe(500);

  const { data } = await adminClient().from('stripe_events').select('id').eq('id', id);

  // L'événement n'est pas marqué traité, donc le rejeu sera pris en compte.
  expect(data ?? []).toHaveLength(0);
});
