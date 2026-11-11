import Link from 'next/link';
import { startCheckoutAction } from '@/app/espace-parent/abonnement/actions';
import { ParentShell } from '@/components/parent-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { stripeIsConfigured } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { listActivePlans } from '@/lib/plans';
import { requireUnlockedParent } from '@/lib/session';
import { formatDate, formatPriceFromCents } from '@over-learn/i18n';

/**
 * L'ABONNEMENT, côté parent.
 *
 * L'écran dit l'état réel, y compris quand il est embarrassant : tant que le
 * compte Stripe n'est pas branché, il l'annonce au lieu d'afficher un bouton
 * qui ne mène nulle part.
 *
 * LES MONTANTS VIENNENT DE `plans`, la même table que le site public et que
 * le paiement. Avant, l'écran n'en affichait aucun, de peur qu'un montant
 * recopié diverge de ce qui est prélevé : c'est maintenant la même source pour
 * les trois, et la synchronisation Stripe part de l'administration.
 */
export const dynamic = 'force-dynamic';

interface AccessState {
  has_access?: boolean;
  status?: string;
  current_period_end?: string | null;
  cancel_at?: string | null;
  trial_ends_at?: string | null;
  /**
   * Le nombre d'enfants inclus, lu par `access_state` dans
   * `max_children_per_account` — le réglage que la base applique vraiment à la
   * création d'un profil. Un second réglage d'affichage existait ; il promettait
   * deux enfants pendant que la base en acceptait six (recette du 11 novembre
   * 2026, n° 3).
   */
  max_children?: number;
}

export default async function BillingPage({
  searchParams,
}: {
  searchParams: Promise<{ ok?: string; e?: string }>;
}) {
  const { client, state } = await requireUnlockedParent('/espace-parent/abonnement');
  const { locale, t } = await getPage(client, state.locale);
  const { ok, e } = await searchParams;

  const [{ data }, plans] = await Promise.all([
    client.rpc('access_state'),
    listActivePlans(client, locale),
  ]);
  const access = (data ?? {}) as AccessState;
  const status = access.status ?? 'none';

  /*
    L'ÉTAT D'UN COUP D'ŒIL (phase E). Une pastille dont le ton suit la situation
    — tout va bien, il faut agir, ou rien en cours — et dont le MOT dit la même
    chose : jamais la couleur seule. Le ton est une présentation de l'état que
    la base a déjà tranché (`access_state`), pas une règle de plus.
  */
  const tone =
    status === 'active' || status === 'trialing'
      ? 'ol-chip--ok'
      : status === 'past_due' || status === 'incomplete'
        ? 'ol-chip--alert'
        : '';

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="billing"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('billing.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <Card>
        <p>
          <span className={`ol-chip ${tone}`}>{t(`billing.status.${status}`)}</span>
        </p>

        {access.trial_ends_at ? (
          <p className="ol-prose">
            {t('billing.trial.until', { date: formatDate(access.trial_ends_at, locale) })}
          </p>
        ) : null}

        {access.current_period_end ? (
          <p className="ol-prose">
            {t(status === 'canceled' ? 'billing.period.end.canceled' : 'billing.period.end', {
              date: formatDate(access.current_period_end, locale),
            })}
          </p>
        ) : null}

        <p className="ol-muted">
          {t('billing.children.covered', { count: access.max_children ?? 2 })}
        </p>

        {stripeIsConfigured() ? null : (
          <p className="ol-alert ol-alert--info">{t('billing.unavailable')}</p>
        )}
      </Card>

      {/* ----------------------------------------------------- les formules
          Une carte par formule en vente, chacune avec son bouton : le
          paiement part de LA formule choisie. Sans Stripe branché, les
          formules restent lisibles et le bouton n'apparaît pas — mieux vaut
          une phrase honnête qu'un bouton qui ne mène nulle part. */}
      <h2>{t('billing.plans.title')}</h2>
      {plans.length === 0 ? (
        <p className="ol-muted">{t('billing.plans.none')}</p>
      ) : (
        <ul className="ol-plan-grid">
          {plans.map((plan) => (
            <li className="ol-card ol-stack ol-stack--tight" key={plan.code}>
              <h3>{plan.name}</h3>
              <p className="ol-amount">
                {t(plan.interval === 'year' ? 'site.pricing.year' : 'site.pricing.month', {
                  price: formatPriceFromCents(plan.amountCents ?? 0, locale, plan.currency, {
                    hideWholeCents: true,
                  }),
                })}
              </p>
              {plan.isDemo ? <p className="ol-hint">{t('site.pricing.provisional')}</p> : null}
              {plan.features.length > 0 ? (
                <ul className="ol-list">
                  {plan.features.map((feature) => (
                    <li key={feature}>{feature}</li>
                  ))}
                </ul>
              ) : null}
              {stripeIsConfigured() ? (
                <form action={startCheckoutAction}>
                  <input name="plan" type="hidden" value={plan.code} />
                  <Submit label={t('billing.plans.choose')} variant="primary" />
                </form>
              ) : null}
            </li>
          ))}
        </ul>
      )}

      <p className="ol-muted ol-prose">{t('billing.cancel.note')}</p>
      <p className="ol-muted ol-prose">{t('billing.withdrawal')}</p>

      <nav className="ol-row">
        <Link className="ol-button" href="/espace-parent">
          {t('common.back')}
        </Link>
      </nav>
    </ParentShell>
  );
}
