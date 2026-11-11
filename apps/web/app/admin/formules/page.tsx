import Link from 'next/link';
import {
  movePlanAction,
  resyncPlanAction,
  savePlanAction,
  togglePlanAction,
} from '@/app/admin/formules/actions';
import { DeleteAction } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, Checkbox, Field, FormStatus, SelectField, Submit, TextArea } from '@/components/ui';
import { deleteBlocker } from '@/lib/admin';
import { stripeIsConfigured } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { planSyncState } from '@/lib/plan-price';
import { listAllPlans, type PlanRow } from '@/lib/plans';
import { findActivePrice, getStripe } from '@/lib/stripe';
import { requireStaff } from '@/lib/staff';
import { formatPriceFromCents } from '@over-learn/i18n';

/**
 * LES FORMULES D'ABONNEMENT — administration.
 *
 * Ce qu'on y fait : créer une formule, la modifier, l'ordonner, la mettre en
 * vente ou l'en retirer. Le site public, l'écran d'abonnement des familles et
 * le paiement lisent tous cette table : un prix changé ici change partout, sans
 * migration ni déploiement — c'est la règle du projet pour tout ce qu'Aïda
 * pilote.
 *
 * Réservé aux administrateurs : un prix est un engagement envers les familles,
 * et la RLS de `plans` n'ouvre l'écriture qu'à ce rôle.
 *
 * UN SEUL FORMULAIRE D'ÉDITION À LA FOIS, ouvert par `?modifier=<code>` ou
 * `?nouvelle=1`. Avec un formulaire par formule, les mêmes champs auraient le
 * même identifiant plusieurs fois dans la page : chaque étiquette désignerait le
 * premier, et le clavier n'atteindrait jamais les autres.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/formules';

/** Montant en centimes -> ce qu'Aïda tape dans le champ (« 9,90 »). */
function amountInput(cents: number | null, locale: string): string {
  if (cents === null) return '';
  return new Intl.NumberFormat(locale, {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
    useGrouping: false,
  }).format(cents / 100);
}

export default async function PlansAdminPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string; nouvelle?: string }>;
}) {
  const { e, ok, modifier, nouvelle } = await searchParams;
  const { client, state, role } = await requireStaff(['admin'], PAGE);
  const { locale, t } = await getPage(client, state.locale);

  const plans = await listAllPlans(client);

  /*
    L'ÉTAT STRIPE DE CHAQUE FORMULE (audit de la PR 21, point 1).

    Une formule n'est « synchronisée » que si le prix ACTIF pour sa clé est
    bien celui qu'elle a enregistré, et dit le même montant, la même devise et
    la même période. Sinon le paiement de cette formule est refusé — et l'écran
    doit le montrer avant qu'une famille ne le découvre.

    Lu à l'ouverture de l'écran, côté serveur, une requête Stripe par formule
    vendable. Sans Stripe configuré, on ne peut rien vérifier : une formule
    sans prix enregistré est « non synchronisée », les autres sans pastille.
    Une formule sans montant ni clé n'a rien à synchroniser.
  */
  const stripe = getStripe();
  const syncState = new Map(
    await Promise.all(
      plans.map(async (plan): Promise<[string, 'synced' | 'unsynced' | null]> => {
        if (plan.amountCents === null || !plan.stripeLookupKey) return [plan.code, null];
        if (!stripe) return [plan.code, plan.stripePriceId ? null : 'unsynced'];
        try {
          const active = await findActivePrice(stripe, plan.stripeLookupKey);
          return [plan.code, planSyncState(active, plan)];
        } catch {
          return [plan.code, 'unsynced'];
        }
      }),
    ),
  );
  // Le motif de non-suppression, une formule par ligne. Il y en a trois ou
  // quatre : le coût de ces appels est sans objet.
  const removable = new Map(
    await Promise.all(
      plans.map(async (plan): Promise<[string, string | null]> => [
        plan.id,
        await deleteBlocker(client, 'plan', plan.id),
      ]),
    ),
  );

  const editing: PlanRow | null = modifier
    ? (plans.find((plan) => plan.code === modifier) ?? null)
    : null;
  const creating = nouvelle === '1';

  const priceOf = (plan: PlanRow): string =>
    plan.amountCents === null
      ? t('admin.plans.amount.none')
      : t(plan.interval === 'year' ? 'site.pricing.year' : 'site.pricing.month', {
          price: formatPriceFromCents(plan.amountCents, locale, plan.currency),
        });

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="plans"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.plans.title')}</h1>
          <p className="ol-prose">{t('admin.plans.intro')}</p>
        </div>
        <Link className="ol-button ol-button--primary" href={`${PAGE}?nouvelle=1`}>
          {t('admin.plans.new')}
        </Link>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      {stripeIsConfigured() ? null : (
        <p className="ol-alert ol-alert--info">{t('admin.plans.stripe.off')}</p>
      )}

      {/* ----------------------------------------------------- la liste */}
      {plans.length === 0 ? (
        <p className="ol-muted">{t('admin.plans.empty')}</p>
      ) : (
        <ul className="ol-list">
          {plans.map((plan, index) => (
            <li key={plan.id}>
              <Card>
                <div className="ol-page-head">
                  <div>
                    <h2>{plan.name.fr ?? plan.code}</h2>
                    <p className="ol-hint">{plan.code}</p>
                  </div>
                  <p className="ol-row">
                    {/* L'état en mots ET en pastille : jamais la couleur seule. */}
                    <span className={`ol-chip ${plan.isActive ? 'ol-chip--ok' : ''}`}>
                      {t(plan.isActive ? 'admin.plans.state.active' : 'admin.plans.state.inactive')}
                    </span>
                    {plan.isDemo ? (
                      <span className="ol-chip">{t('admin.plans.state.demo')}</span>
                    ) : null}
                    {syncState.get(plan.code) === 'unsynced' ? (
                      <span className="ol-chip ol-chip--alert">
                        {t('admin.plans.state.unsynced')}
                      </span>
                    ) : null}
                    {syncState.get(plan.code) === 'synced' ? (
                      <span className="ol-chip ol-chip--ok">{t('admin.plans.state.synced')}</span>
                    ) : null}
                  </p>
                </div>

                <p className="ol-amount">{priceOf(plan)}</p>
                <p className="ol-hint">
                  {plan.stripePriceId
                    ? t('admin.plans.stripe.current', { price: plan.stripePriceId })
                    : t('admin.plans.stripe.none')}
                </p>

                <nav className="ol-row">
                  <Link className="ol-button" href={`${PAGE}?modifier=${plan.code}`}>
                    {t('admin.action.edit')}
                  </Link>

                  <form action={togglePlanAction}>
                    <input name="id" type="hidden" value={plan.id} />
                    <input name="active" type="hidden" value={plan.isActive ? '0' : '1'} />
                    <Submit
                      label={t(plan.isActive ? 'admin.plans.deactivate' : 'admin.plans.activate')}
                    />
                  </form>

                  {/* Le recours, sur la formule même : tant qu'elle n'est pas
                      resynchronisée, son paiement est refusé. */}
                  {syncState.get(plan.code) === 'unsynced' && stripe ? (
                    <form action={resyncPlanAction}>
                      <input name="code" type="hidden" value={plan.code} />
                      <Submit label={t('admin.plans.resync')} variant="primary" />
                    </form>
                  ) : null}

                  {index > 0 ? (
                    <form action={movePlanAction}>
                      <input name="id" type="hidden" value={plan.id} />
                      <input name="direction" type="hidden" value="up" />
                      <Submit label={t('admin.plans.up')} />
                    </form>
                  ) : null}
                  {index < plans.length - 1 ? (
                    <form action={movePlanAction}>
                      <input name="id" type="hidden" value={plan.id} />
                      <input name="direction" type="hidden" value="down" />
                      <Submit label={t('admin.plans.down')} />
                    </form>
                  ) : null}

                  {/* Supprimer tant qu'aucun tarif Stripe n'y est rattaché :
                      après, des paiements peuvent s'y référer. La base le
                      vérifie, l'écran ne fait que l'annoncer avant le clic. */}
                  <DeleteAction
                    blocker={removable.get(plan.id) ?? null}
                    entity="plan"
                    id={plan.id}
                    next={PAGE}
                    t={t}
                  />
                </nav>
              </Card>
            </li>
          ))}
        </ul>
      )}

      {/* ----------------------------------------------------- l'éditeur */}
      {editing || creating ? (
        <Card>
          <h2>
            {editing
              ? t('admin.plans.edit', { name: editing.name.fr ?? editing.code })
              : t('admin.plans.new')}
          </h2>

          <form action={savePlanAction} className="ol-stack ol-stack--tight">
            {editing ? <input name="id" type="hidden" value={editing.id} /> : null}
            {editing ? null : (
              <input name="sort_order" type="hidden" value={String(plans.length + 1)} />
            )}

            <Field
              defaultValue={editing?.code ?? ''}
              hint={t('admin.plans.field.code.hint')}
              label={t('admin.plans.field.code')}
              name="code"
            />
            <Field
              defaultValue={editing?.name.fr ?? ''}
              label={t('admin.plans.field.name.fr')}
              name="name_fr"
            />
            <Field
              defaultValue={editing?.name.en ?? ''}
              label={t('admin.plans.field.name.en')}
              name="name_en"
              required={false}
            />
            <TextArea
              defaultValue={(editing?.features.fr ?? []).join('\n')}
              hint={t('admin.plans.field.features.hint')}
              label={t('admin.plans.field.features.fr')}
              name="features_fr"
              required={false}
            />
            <TextArea
              defaultValue={(editing?.features.en ?? []).join('\n')}
              label={t('admin.plans.field.features.en')}
              name="features_en"
              required={false}
            />
            <Field
              defaultValue={amountInput(editing?.amountCents ?? null, locale)}
              hint={t('admin.plans.field.amount.hint')}
              inputMode="text"
              label={t('admin.plans.field.amount')}
              name="amount"
              required={false}
            />
            <SelectField
              defaultValue={editing?.currency ?? 'EUR'}
              label={t('admin.plans.field.currency')}
              name="currency"
              options={[{ value: 'EUR', label: 'EUR' }]}
            />
            <SelectField
              defaultValue={editing?.interval ?? 'month'}
              label={t('admin.plans.field.interval')}
              name="interval"
              options={[
                { value: 'month', label: t('admin.plans.interval.month') },
                { value: 'year', label: t('admin.plans.interval.year') },
              ]}
            />
            <Field
              defaultValue={String(editing?.trialDays ?? 0)}
              hint={t('admin.plans.field.trial.hint')}
              inputMode="numeric"
              label={t('admin.plans.field.trial')}
              name="trial_days"
            />
            <Field
              defaultValue={editing?.stripeLookupKey ?? ''}
              hint={t('admin.plans.field.lookup.hint')}
              label={t('admin.plans.field.lookup')}
              name="stripe_lookup_key"
              required={false}
            />
            <Checkbox
              defaultChecked={editing?.isActive ?? false}
              label={t('admin.plans.field.active')}
              name="is_active"
            />

            <Submit label={t('admin.plans.save')} variant="primary" />
          </form>

          <p>
            <Link href={PAGE}>{t('common.cancel')}</Link>
          </p>
        </Card>
      ) : null}
    </AdminShell>
  );
}
