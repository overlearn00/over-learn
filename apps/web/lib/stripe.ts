import Stripe from 'stripe';
import { stripeApiBase, stripeSecretKey } from '@/lib/env';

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
  const base = stripeApiBase();
  return new Stripe(key, {
    // Un parent attend devant l'écran : mieux vaut lui dire que Stripe ne répond pas
    // que le laisser quatre-vingts secondes, la valeur par défaut, devant rien.
    timeout: 10_000,
    maxNetworkRetries: 1,
    ...(base
      ? { protocol: 'http' as const, host: base.hostname, port: base.port, telemetry: false }
      : {}),
  });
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
  return (await findActivePrice(stripe, lookupKey))?.id ?? null;
}

/** Le prix ACTIF qui porte cette clé de recherche, ou `null`. */
export async function findActivePrice(
  stripe: Stripe,
  lookupKey: string,
): Promise<Stripe.Price | null> {
  const prices = await stripe.prices.list({ lookup_keys: [lookupKey], active: true, limit: 1 });
  return prices.data[0] ?? null;
}

// ------------------------------------------------------------ formules
export interface PlanForStripe {
  code: string;
  /** Nom français : c'est lui qui s'affiche dans le tableau de bord Stripe. */
  name: string;
  amountCents: number;
  currency: string;
  interval: 'month' | 'year';
  lookupKey: string;
  /** Le prix que la formule connaît déjà, ou `null`. */
  knownPriceId: string | null;
}

/**
 * ALIGNE STRIPE SUR UNE FORMULE, côté serveur uniquement.
 *
 * Appelée par l'action d'enregistrement de l'administration, jamais par le
 * navigateur : la clé secrète ne quitte pas le serveur, et `getStripe()`
 * refuse une clé live — ce chemin ne tourne qu'en mode test.
 *
 * UN PRIX STRIPE EST IMMUABLE. On ne modifie pas un montant : on crée un
 * nouveau prix, on lui TRANSFÈRE la clé de recherche (`transfer_lookup_key`),
 * et on archive l'ancien. Les abonnés en cours gardent le prix qu'ils ont
 * souscrit — Stripe les y laisse —, et le prochain paiement trouve le nouveau
 * par la clé. Si rien n'a changé (même montant, même devise, même période), on
 * ne crée rien : enregistrer deux fois une formule ne doit pas laisser deux
 * prix.
 *
 * Le produit Stripe porte un identifiant DÉRIVÉ du code de la formule
 * (`ol_plan_<code>`) : on le retrouve sans rien stocker, et une deuxième
 * synchronisation ne crée pas un deuxième produit.
 *
 * DEUX APPELS EN MÊME TEMPS (un bouton touché deux fois) laissent un seul prix :
 * la création porte une clé d'idempotence, et Stripe rend au second le prix du
 * premier. La clé contient le prix actif et le prix connu de la formule : revenir
 * plus tard au même montant est donc une nouvelle demande, pas une répétition.
 */
export async function syncPlanPrice(
  stripe: Stripe,
  plan: PlanForStripe,
): Promise<{ priceId: string; created: boolean }> {
  const productId = `ol_plan_${plan.code.replaceAll('-', '_')}`;

  try {
    await stripe.products.retrieve(productId);
    await stripe.products.update(productId, { name: plan.name, active: true });
  } catch {
    try {
      await stripe.products.create({
        id: productId,
        name: plan.name,
        metadata: { plan_code: plan.code },
      });
    } catch (cause) {
      // L'autre appel vient de le créer : c'est le produit voulu.
      if ((cause as { code?: string }).code !== 'resource_already_exists') throw cause;
    }
  }

  const current = (
    await stripe.prices.list({ lookup_keys: [plan.lookupKey], active: true, limit: 1 })
  ).data[0];

  const unchanged =
    current !== undefined &&
    current.unit_amount === plan.amountCents &&
    current.currency === plan.currency.toLowerCase() &&
    current.recurring?.interval === plan.interval &&
    current.product === productId;

  if (unchanged) return { priceId: current.id, created: false };

  const created = await stripe.prices.create(
    {
      product: productId,
      unit_amount: plan.amountCents,
      currency: plan.currency.toLowerCase(),
      recurring: { interval: plan.interval },
      lookup_key: plan.lookupKey,
      transfer_lookup_key: true,
      metadata: { plan_code: plan.code },
    },
    {
      idempotencyKey: [
        productId,
        plan.lookupKey,
        plan.amountCents,
        plan.currency.toLowerCase(),
        plan.interval,
        current?.id ?? 'none',
        plan.knownPriceId ?? 'none',
      ].join(':'),
    },
  );

  // L'ancien prix est ARCHIVÉ, pas supprimé : Stripe ne supprime pas un prix
  // qui a servi, et les abonnements en cours y restent attachés.
  if (current) await stripe.prices.update(current.id, { active: false });

  return { priceId: created.id, created: true };
}
