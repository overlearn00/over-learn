import Link from 'next/link';
import {
  cancelContractAction,
  checkContractAction,
  openPortalAction,
  resumeContractAction,
  startCheckoutAction,
} from '@/app/espace-parent/abonnement/actions';
import { ParentShell } from '@/components/parent-shell';
import { Card, ConfirmAction, FormStatus, Submit } from '@/components/ui';
import { stripeIsConfigured } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { listActivePlans } from '@/lib/plans';
import { requireUnlockedParent } from '@/lib/session';
import { refreshFamilyQuietly } from '@/lib/subscription';
import { formatDate, formatPriceFromCents } from '@over-learn/i18n';

/**
 * L'ABONNEMENT, côté parent.
 *
 * L'écran dit l'état réel, y compris quand il est embarrassant : tant que le
 * compte Stripe n'est pas branché, il l'annonce au lieu d'afficher un bouton
 * qui ne mène nulle part.
 *
 * DEUX ÉCRANS EN UN, et c'est la base qui tranche (`has_contract`). Un abonné voit sa
 * formule, ce qu'il paie et comment résilier, jamais un second bouton d'achat. Les
 * autres voient les formules, dont les montants viennent de `plans`, comme le site
 * public. Le prix d'un abonné vient de SON abonnement : il garde le sien quand la
 * formule en change.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/espace-parent/abonnement';

interface AccessState {
  has_access?: boolean;
  status?: string;
  current_period_end?: string | null;
  trial_ends_at?: string | null;
  /** Un contrat que Stripe peut encore prélever. */
  has_contract?: boolean;
  /** Le nom de la formule, par langue. */
  plan_name?: Record<string, string> | null;
  amount_cents?: number | null;
  currency?: string | null;
  billing_interval?: string | null;
  next_debit_at?: string | null;
  /** Paiement en retard : jusqu'à quand l'accès tient. */
  grace_ends_at?: string | null;
  refunded?: boolean;
  /** L'échéance est passée, sans confirmation du renouvellement. */
  unconfirmed?: boolean;
  unconfirmed_until?: string | null;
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
  searchParams: Promise<{ ok?: string; e?: string; attente?: string }>;
}) {
  const { client, state, userId } = await requireUnlockedParent(PAGE);
  const { locale, t } = await getPage(client, state.locale);
  const { ok, e, attente } = await searchParams;

  // L'état vient de la base ; Stripe est relu d'abord, au plus toutes les dix minutes.
  await refreshFamilyQuietly(userId);
  const [{ data }, plans] = await Promise.all([
    client.rpc('access_state'),
    listActivePlans(client, locale),
  ]);
  const access = (data ?? {}) as AccessState;
  const status = access.status ?? 'none';
  const subscribed = access.has_contract === true;
  // Un contrat déjà confirmé l'emporte sur ce que dit l'adresse.
  const pending = attente === '1' && !subscribed;
  const payable = stripeIsConfigured();

  const planName = access.plan_name?.[locale] ?? access.plan_name?.fr;
  const price =
    typeof access.amount_cents === 'number' && access.currency
      ? t(access.billing_interval === 'year' ? 'site.pricing.year' : 'site.pricing.month', {
          price: formatPriceFromCents(access.amount_cents, locale, access.currency, {
            hideWholeCents: true,
          }),
        })
      : null;
  const amount =
    typeof access.amount_cents === 'number' && access.currency
      ? formatPriceFromCents(access.amount_cents, locale, access.currency, { hideWholeCents: true })
      : null;
  const endDate = access.current_period_end ? formatDate(access.current_period_end, locale) : null;
  const ending = subscribed && status === 'canceled';
  const late = status === 'past_due';

  /*
    L'ÉTAT D'UN COUP D'ŒIL (phase E). Une pastille dont le ton suit la situation
    — tout va bien, il faut agir, ou rien en cours — et dont le MOT dit la même
    chose : jamais la couleur seule. Le ton est une présentation de l'état que
    la base a déjà tranché (`access_state`), pas une règle de plus.
  */
  const tone =
    !access.unconfirmed && (status === 'active' || status === 'trialing')
      ? 'ol-chip--ok'
      : access.unconfirmed || status === 'past_due' || status === 'incomplete'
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
      {e === 'billing.unconfirmed' || (e === 'billing.check.wait' && !access.unconfirmed) ? (
        <form action={checkContractAction}>
          <Submit label={t('billing.unconfirmed.check')} />
        </form>
      ) : null}

      <Card>
        <p>
          <span className={`ol-chip ${tone}`}>
            {t(`billing.status.${access.unconfirmed ? 'unconfirmed' : status}`)}
          </span>
        </p>

        {planName && subscribed ? (
          <p className="ol-prose">{t('billing.plan.current', { plan: planName })}</p>
        ) : null}
        {price && subscribed ? <p className="ol-amount">{price}</p> : null}

        {access.trial_ends_at ? (
          <p className="ol-prose">
            {t('billing.trial.until', { date: formatDate(access.trial_ends_at, locale) })}
          </p>
        ) : null}

        {access.next_debit_at && amount ? (
          <p className="ol-prose">
            {t('billing.next.debit', {
              price: amount,
              date: formatDate(access.next_debit_at, locale),
            })}
          </p>
        ) : endDate && !late ? (
          <p className="ol-prose">
            {t(status === 'canceled' ? 'billing.period.end.canceled' : 'billing.period.end', {
              date: endDate,
            })}
          </p>
        ) : null}

        {access.unconfirmed ? (
          <>
            <p className="ol-alert ol-alert--info">
              {access.unconfirmed_until
                ? t('billing.renewal.waiting', {
                    date: formatDate(access.unconfirmed_until, locale),
                  })
                : t('billing.renewal.closed')}
            </p>
            {payable ? (
              <form action={checkContractAction}>
                <Submit label={t('billing.unconfirmed.check')} />
              </form>
            ) : null}
          </>
        ) : null}

        {access.refunded ? (
          <p className="ol-alert ol-alert--info">{t('billing.refunded')}</p>
        ) : late ? (
          <p className="ol-alert ol-alert--error">
            {t(access.has_access === false ? 'billing.overdue.closed' : 'billing.overdue')}
          </p>
        ) : null}
        {access.grace_ends_at ? (
          <p className="ol-prose">
            {t('billing.grace.until', { date: formatDate(access.grace_ends_at, locale) })}
          </p>
        ) : null}

        <p className="ol-muted">
          {t('billing.children.covered', { count: access.max_children ?? 2 })}
        </p>

        {payable ? null : <p className="ol-alert ol-alert--info">{t('billing.unavailable')}</p>}
      </Card>

      {pending ? (
        <Card>
          <p className="ol-alert ol-alert--info" role="status">
            {t('billing.pending')}
          </p>
          <p>
            <Link className="ol-button" href={`${PAGE}?attente=1`}>
              {t('billing.pending.refresh')}
            </Link>
          </p>
        </Card>
      ) : null}

      {/* ------------------------------------------------- gérer son contrat
          La résiliation ne dépend pas du portail de Stripe : il se configure
          ailleurs, et un parent ne doit jamais rester sans sortie. */}
      {subscribed && payable ? (
        <Card>
          <form action={openPortalAction}>
            <Submit
              label={t('billing.portal.open')}
              {...(status === 'past_due' ? { variant: 'primary' as const } : {})}
            />
          </form>
          {ending ? (
            <form action={resumeContractAction}>
              <Submit label={t('billing.resume')} />
            </form>
          ) : (
            <ConfirmAction
              label={t('billing.cancel.contract')}
              target={
                access.refunded
                  ? t('billing.cancel.effect.refunded')
                  : endDate && !late
                    ? t('billing.cancel.effect', { date: endDate })
                    : t('billing.cancel.effect.now')
              }
            >
              <form action={cancelContractAction}>
                <Submit label={t('billing.cancel.contract')} variant="danger" />
              </form>
            </ConfirmAction>
          )}
        </Card>
      ) : null}

      {/* ----------------------------------------------------- les formules
          Une carte par formule en vente, chacune avec son bouton : le
          paiement part de LA formule choisie. Sans Stripe branché, les
          formules restent lisibles et le bouton n'apparaît pas — mieux vaut
          une phrase honnête qu'un bouton qui ne mène nulle part. */}
      {subscribed || pending ? null : (
        <>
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
                  {payable ? (
                    <form action={startCheckoutAction}>
                      <input name="plan" type="hidden" value={plan.code} />
                      <Submit label={t('billing.plans.choose')} variant="primary" />
                    </form>
                  ) : null}
                </li>
              ))}
            </ul>
          )}
        </>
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
