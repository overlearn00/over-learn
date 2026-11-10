import Link from 'next/link';
import { startCheckoutAction } from '@/app/espace-parent/abonnement/actions';
import { ParentShell } from '@/components/parent-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { stripeIsConfigured } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { requireUnlockedParent } from '@/lib/session';
import { formatDate } from '@over-learn/i18n';

/**
 * L'ABONNEMENT, côté parent.
 *
 * L'écran dit l'état réel, y compris quand il est embarrassant : tant que le
 * compte Stripe n'est pas branché, il l'annonce au lieu d'afficher un bouton
 * qui ne mène nulle part.
 *
 * Aucun montant n'est affiché ici : le prix vit chez Stripe, et l'afficher de
 * mémoire garantirait qu'il diverge un jour de ce qui est prélevé.
 */
export const dynamic = 'force-dynamic';

interface AccessState {
  has_access?: boolean;
  status?: string;
  current_period_end?: string | null;
  cancel_at?: string | null;
  trial_ends_at?: string | null;
  tier_child_count?: number;
}

export default async function BillingPage({
  searchParams,
}: {
  searchParams: Promise<{ ok?: string; e?: string }>;
}) {
  const { client, state } = await requireUnlockedParent('/espace-parent/abonnement');
  const { locale, t } = await getPage(client, state.locale);
  const { ok, e } = await searchParams;

  const { data } = await client.rpc('access_state');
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
          {t('billing.children.covered', { count: access.tier_child_count ?? 2 })}
        </p>

        {stripeIsConfigured() ? (
          <form action={startCheckoutAction}>
            <Submit label={t('billing.subscribe')} variant="primary" />
          </form>
        ) : (
          <p className="ol-alert ol-alert--info">{t('billing.unavailable')}</p>
        )}
      </Card>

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
