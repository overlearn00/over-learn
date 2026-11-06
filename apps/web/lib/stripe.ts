import Stripe from 'stripe';
import { stripeSecretKey } from '@/lib/env';

/**
 * ACCÈS À STRIPE, CÔTÉ SERVEUR UNIQUEMENT.
 *
 * Ce module ne doit jamais être importé depuis un composant client : il lit la
 * clé secrète. La règle ESLint du projet interdit déjà `process.env` ailleurs
 * que dans `lib/env.ts`, et la barrière « rien en dur » refuse une clé secrète
 * préfixée `NEXT_PUBLIC_`.
 *
 * Rend `null` quand Stripe n'est pas configuré. Les appelants doivent le
 * traiter comme un cas normal, pas comme une panne : en phase 2c, le compte
 * Stripe de test n'existe pas encore, et l'application doit tourner sans.
 */
export function getStripe(): Stripe | null {
  const key = stripeSecretKey();
  if (!key) return null;

  // Une clé live n'a rien à faire ici. La phase 2c est en mode test, et se
  // tromper de clé coûterait de vrais prélèvements sur de vraies cartes.
  if (key.startsWith('sk_live_') || key.startsWith('rk_live_')) {
    throw new Error(
      'STRIPE_SECRET_KEY est une clé live. La phase 2c fonctionne en mode test : utiliser une clé sk_test_.',
    );
  }

  // Version d'API non précisée : la bibliothèque utilise celle qu'elle
  // connaît, et la figer ici obligerait à la corriger à chaque mise à jour du
  // paquet sans que le code ait changé.
  return new Stripe(key);
}

/**
 * Le tarif, retrouvé par sa CLÉ et non par son identifiant.
 *
 * Un `price_...` écrit dans le code ou en base fige un tarif : changer de prix
 * demanderait un déploiement, et l'ancien identifiant survivrait quelque part.
 * Avec un `lookup_key`, Aïda crée un nouveau tarif dans Stripe, lui donne la
 * même clé, et le changement prend effet sans toucher au code.
 */
export async function findPriceId(stripe: Stripe, lookupKey: string): Promise<string | null> {
  const prices = await stripe.prices.list({ lookup_keys: [lookupKey], active: true, limit: 1 });
  return prices.data[0]?.id ?? null;
}
