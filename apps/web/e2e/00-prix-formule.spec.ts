import { expect, test } from '@playwright/test';
import { planSyncState, priceMatchesPlan } from '../lib/plan-price';

/**
 * LE PRIX FACTURÉ EST CELUI QU'ON AFFICHE — tests unitaires.
 *
 * Aucun appel à Stripe : `priceMatchesPlan` et `planSyncState` sont pures. Ce
 * sont elles qui font refuser un paiement et afficher « non synchronisée » ;
 * la synchronisation elle-même ne se teste pas ici sans clé Stripe de test.
 */

const PLAN = { amountCents: 990, currency: 'EUR', interval: 'month' as const };
const PRICE = {
  id: 'price_a',
  unit_amount: 990,
  currency: 'eur',
  recurring: { interval: 'month' },
};

test('même montant, même devise, même période : le paiement peut partir', () => {
  // Stripe écrit les devises en minuscules, la formule en majuscules.
  expect(priceMatchesPlan(PRICE, PLAN)).toBe(true);
});

test('un montant différent refuse le paiement', () => {
  expect(priceMatchesPlan({ ...PRICE, unit_amount: 1490 }, PLAN)).toBe(false);
});

test('une devise ou une période différente refuse le paiement', () => {
  expect(priceMatchesPlan({ ...PRICE, currency: 'usd' }, PLAN)).toBe(false);
  expect(priceMatchesPlan({ ...PRICE, recurring: { interval: 'year' } }, PLAN)).toBe(false);
  // Un prix ponctuel n'a pas de période : ce n'est pas un abonnement.
  expect(priceMatchesPlan({ ...PRICE, recurring: null }, PLAN)).toBe(false);
});

test('une formule sans montant ne correspond à aucun prix', () => {
  expect(priceMatchesPlan(PRICE, { ...PLAN, amountCents: null })).toBe(false);
});

test("l'administration dit « non synchronisée » dans les trois cas", () => {
  const plan = { ...PLAN, stripePriceId: 'price_a' };

  expect(planSyncState(PRICE, plan)).toBe('synced');
  // Aucun prix actif pour la clé.
  expect(planSyncState(null, plan)).toBe('unsynced');
  // La formule n'a jamais été synchronisée.
  expect(planSyncState(PRICE, { ...plan, stripePriceId: null })).toBe('unsynced');
  // Le prix actif a été remplacé dans Stripe, directement.
  expect(planSyncState({ ...PRICE, id: 'price_b' }, plan)).toBe('unsynced');
  // Même identifiant, mais le montant de la formule a changé pendant que
  // Stripe était absent.
  expect(planSyncState(PRICE, { ...plan, amountCents: 1290 })).toBe('unsynced');
});
