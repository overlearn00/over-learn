'use server';

import { redirect } from 'next/navigation';
import { writeErrorKey } from '@/lib/errors';
import { getPlanByCode } from '@/lib/plans';
import { requireStaff } from '@/lib/staff';
import { getStripe, syncPlanPrice } from '@/lib/stripe';

/**
 * ÉCRITURE D'UNE FORMULE D'ABONNEMENT — administrateurs seulement.
 *
 * La base tient les règles : RLS réservée aux admins, contraintes sur le code,
 * la clé Stripe, la devise, et surtout « une formule active a un montant ».
 * Ces contrôles sont refaits ici seulement pour rendre un message lisible
 * avant d'écrire ; s'ils manquaient, la base refuserait quand même.
 *
 * Le journal est tenu par un trigger en base (`audit_plan_change`) : chaque
 * création, modification et suppression y est inscrite avec ce qui a changé,
 * sans que cette action ait à s'en souvenir.
 *
 * STRIPE est aligné APRÈS l'écriture, côté serveur. Si Stripe n'est pas
 * configuré ou refuse, la formule est quand même enregistrée, et le message le
 * dit : l'administration ne doit pas perdre une saisie parce qu'un service
 * extérieur est indisponible.
 */

const PAGE = '/admin/formules';
const CODE = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;
const LOOKUP = /^[a-z0-9_]{3,64}$/u;
const INTERVALS = new Set(['month', 'year']);
const CURRENCIES = new Set(['EUR']);

function text(formData: FormData, name: string): string {
  return String(formData.get(name) ?? '').trim();
}

/** Une ligne par point ; les lignes vides ne comptent pas. */
function lines(formData: FormData, name: string): string[] {
  return text(formData, name)
    .split(/\r?\n/u)
    .map((line) => line.trim())
    .filter((line) => line.length > 0);
}

/**
 * « 9,90 », « 9.90 », « 12 » -> centimes. Vide -> `null` (montant à décider).
 *
 * C'est une conversion de SAISIE, pas un calcul de prix : la virgule
 * française est acceptée parce que c'est ce qu'Aïda tape.
 */
function readAmount(raw: string): number | null | 'invalid' {
  if (raw === '') return null;
  // `\s` couvre aussi les espaces insécables, ordinaires et fines, qu'un
  // copier-coller depuis un tableur glisse dans un montant.
  const normalized = raw.replaceAll(/\s/gu, '').replace(',', '.');
  if (!/^\d+(\.\d{1,2})?$/u.test(normalized)) return 'invalid';
  return Math.round(Number(normalized) * 100);
}

export async function savePlanAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  const code = text(formData, 'code');
  const nameFr = text(formData, 'name_fr');
  const nameEn = text(formData, 'name_en');
  const featuresFr = lines(formData, 'features_fr');
  const featuresEn = lines(formData, 'features_en');
  const amount = readAmount(text(formData, 'amount'));
  const currency = text(formData, 'currency') || 'EUR';
  const interval = text(formData, 'interval');
  const trialDays = Math.trunc(Number(text(formData, 'trial_days') || '0'));
  const lookupKey = text(formData, 'stripe_lookup_key');
  const isActive = formData.get('is_active') === '1';

  if (!CODE.test(code)) redirect(`${PAGE}?e=admin.error.slug`);
  if (nameFr.length === 0) redirect(`${PAGE}?e=admin.error.frRequired`);
  if (amount === 'invalid') redirect(`${PAGE}?e=admin.plans.error.amount`);
  if (!INTERVALS.has(interval) || !CURRENCIES.has(currency)) redirect(`${PAGE}?e=error.generic`);
  if (!Number.isFinite(trialDays) || trialDays < 0 || trialDays > 90) {
    redirect(`${PAGE}?e=admin.plans.error.trial`);
  }
  if (lookupKey !== '' && !LOOKUP.test(lookupKey)) redirect(`${PAGE}?e=admin.plans.error.lookup`);
  if (isActive && amount === null) redirect(`${PAGE}?e=admin.plans.error.activeNeedsAmount`);

  const { client } = await requireStaff(['admin'], PAGE);

  const row = {
    code,
    name: nameEn ? { fr: nameFr, en: nameEn } : { fr: nameFr },
    features: featuresEn.length > 0 ? { fr: featuresFr, en: featuresEn } : { fr: featuresFr },
    amount_cents: amount,
    currency,
    billing_interval: interval as 'month' | 'year',
    trial_days: trialDays,
    stripe_lookup_key: lookupKey === '' ? null : lookupKey,
    is_active: isActive,
  };

  const refusal = writeErrorKey(
    id
      ? await client.from('plans').update(row).eq('id', id).select('id')
      : await client
          .from('plans')
          .insert({ ...row, sort_order: Math.trunc(Number(text(formData, 'sort_order') || '0')) })
          .select('id'),
  );
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  redirect(`${PAGE}?ok=${await syncWithStripe(code)}`);
}

/**
 * Aligne Stripe sur la formule enregistrée, et dit ce qui s'est passé.
 *
 * Rend la clé du message à afficher : prix créé, prix inchangé, Stripe non
 * configuré (ou formule sans montant ni clé), ou refus de Stripe.
 */
async function syncWithStripe(code: string): Promise<string> {
  const stripe = getStripe();
  if (!stripe) return 'admin.plans.stripe.skipped';

  const { client } = await requireStaff(['admin'], PAGE);
  const plan = await getPlanByCode(client, code);
  if (!plan || plan.amountCents === null || !plan.stripeLookupKey) {
    return 'admin.plans.stripe.skipped';
  }

  try {
    const { priceId, created } = await syncPlanPrice(stripe, {
      code: plan.code,
      name: plan.name.fr ?? plan.code,
      amountCents: plan.amountCents,
      currency: plan.currency,
      interval: plan.interval,
      lookupKey: plan.stripeLookupKey,
    });

    if (priceId !== plan.stripePriceId) {
      const refusal = writeErrorKey(
        await client
          .from('plans')
          .update({ stripe_price_id: priceId })
          .eq('code', code)
          .select('code'),
      );
      // Le prix existe chez Stripe mais la formule ne le connaît pas : son
      // paiement serait refusé, et l'écran ne doit pas la dire synchronisée.
      if (refusal) return 'admin.plans.stripe.failed';
    }

    return created ? 'admin.plans.stripe.synced' : 'admin.plans.stripe.unchanged';
  } catch {
    return 'admin.plans.stripe.failed';
  }
}

/** Mettre en vente ou retirer de la vente. La base refuse une formule sans montant. */
export async function togglePlanAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  const active = formData.get('active') === '1';

  const { client } = await requireStaff(['admin'], PAGE);
  const written = await client
    .from('plans')
    .update({ is_active: active })
    .eq('id', id)
    .select('id');

  if (written.error) redirect(`${PAGE}?e=admin.plans.error.activeNeedsAmount`);
  const refusal = writeErrorKey(written);
  if (refusal) redirect(`${PAGE}?e=${refusal}`);
  redirect(`${PAGE}?ok=admin.plans.saved`);
}

/**
 * Monter ou descendre une formule : échange son rang avec sa voisine.
 *
 * Deux écritures et non une renumérotation de toute la liste : chaque
 * changement d'ordre laisse ainsi exactement deux lignes dans le journal.
 */
export async function movePlanAction(formData: FormData): Promise<void> {
  const id = text(formData, 'id');
  const direction = text(formData, 'direction') === 'up' ? -1 : 1;

  const { client } = await requireStaff(['admin'], PAGE);
  const { data } = await client
    .from('plans')
    .select('id, sort_order')
    .order('sort_order')
    .order('code');

  const rows = data ?? [];
  const index = rows.findIndex((row) => row.id === id);
  const other = rows[index + direction];
  const self = rows[index];
  if (!self || !other) redirect(PAGE);

  // Rangs égaux (formules créées avec le même ordre) : on les départage avant
  // d'échanger, sinon l'échange ne changerait rien.
  const selfOrder = self.sort_order === other.sort_order ? index : self.sort_order;
  const otherOrder = self.sort_order === other.sort_order ? index + direction : other.sort_order;

  const first = writeErrorKey(
    await client.from('plans').update({ sort_order: otherOrder }).eq('id', self.id).select('id'),
  );
  const second = writeErrorKey(
    await client.from('plans').update({ sort_order: selfOrder }).eq('id', other.id).select('id'),
  );
  const refusal = first ?? second;
  if (refusal) redirect(`${PAGE}?e=${refusal}`);
  redirect(PAGE);
}

/**
 * RESYNCHRONISER une formule avec Stripe, sans rien changer d'autre.
 *
 * Le recours quand l'écran affiche « non synchronisée » : une synchronisation
 * a échoué, Stripe était absent au moment d'enregistrer, ou un prix a été
 * modifié directement dans Stripe. Tant qu'elle n'est pas faite, le paiement
 * de cette formule est refusé (le prix facturé ne serait pas celui affiché).
 */
export async function resyncPlanAction(formData: FormData): Promise<void> {
  const code = text(formData, 'code');
  if (!CODE.test(code)) redirect(`${PAGE}?e=error.generic`);
  redirect(`${PAGE}?ok=${await syncWithStripe(code)}`);
}
