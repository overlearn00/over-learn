import { formatDate } from '@over-learn/i18n';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { findFamily } from '@/lib/pilotage';
import { getStaffLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/**
 * ASSISTANCE AUX FAMILLES.
 *
 * Le rôle `support` existait depuis la phase 0 et ne servait à rien : il
 * pouvait lire `parents` et `children`, mais rien ne lui disait où chercher.
 *
 * Ce que cet écran montre, et ce qu'il ne montre pas, est le cœur du sujet.
 *
 * IL MONTRE l'état du compte — consentement à jour, abonnement, prénoms et
 * niveaux. C'est ce qu'il faut pour répondre à « mon abonnement ne marche
 * pas » ou « mon enfant ne voit pas ses exercices ».
 *
 * IL NE MONTRE PAS le travail de l'enfant : ni ses réponses, ni ses messages,
 * ni son avatar. Et ce n'est pas l'écran qui le décide — la fonction en base ne
 * les rend pas. Même une erreur d'affichage ici ne pourrait pas les faire
 * apparaître.
 *
 * La recherche se fait par adresse EXACTE. Par fragment, elle laisserait
 * parcourir la base des clients, ce qui n'est pas de l'assistance.
 */
export const dynamic = 'force-dynamic';

export default async function AdminFamiliesPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string; e?: string; ok?: string }>;
}) {
  const params = await searchParams;
  const email = (params.q ?? '').trim();

  const { client, state, role } = await requireStaff(['admin', 'support']);
  const { locale, t } = await getPage(client, state.locale);

  const [{ family, errorKey }, levels] = await Promise.all([
    email.length > 0 ? findFamily(client, email) : { family: null, errorKey: null },
    getStaffLevels(client, locale, t),
  ]);

  const levelLabel = new Map(levels.map((level) => [level.value, level.label]));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="families"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.families.title')}</h1>
      <FormStatus errorKey={errorKey ?? params.e} successKey={params.ok} t={t} />

      <p className="ol-alert ol-alert--info">{t('admin.families.intro')}</p>

      <Card>
        <form action="/admin/familles" className="ol-stack ol-stack--tight" method="get">
          <Field
            autoComplete="off"
            defaultValue={email}
            hint={t('admin.families.search.hint')}
            label={t('admin.families.search')}
            name="q"
            type="email"
          />
          <Submit label={t('admin.filter.submit')} />
        </form>
      </Card>

      {email.length > 0 && !family && !errorKey ? (
        <p className="ol-muted">{t('admin.families.notFound')}</p>
      ) : null}

      {family ? (
        <>
          <Card>
            <h2>{family.displayName ?? email}</h2>
            <p className="ol-hint">
              {t('admin.families.createdAt', {
                date: formatDate(new Date(family.createdAt), locale),
              })}
            </p>
            <p className="ol-muted">
              {family.consentIsCurrent
                ? t('admin.families.consent.ok')
                : t('admin.families.consent.stale')}
            </p>
            <p className="ol-muted">
              {t('admin.pair', {
                label: t('admin.families.subscription'),
                value: t(`billing.status.${family.subscriptionStatus}`),
              })}
            </p>
            {family.isTestAccount ? (
              <p className="ol-alert ol-alert--info">{t('admin.families.testAccount')}</p>
            ) : null}
          </Card>

          <Card>
            <h2>{t('admin.families.children')}</h2>
            <p className="ol-hint">{t('admin.families.children.limits')}</p>
            {family.children.length === 0 ? (
              <p className="ol-muted">{t('admin.families.children.none')}</p>
            ) : (
              <ul className="ol-list">
                {family.children.map((child) => (
                  <li key={`${child.first_name}-${child.level_code}`}>
                    {t('admin.pair', {
                      label: child.first_name,
                      value: levelLabel.get(child.level_code) ?? child.level_code,
                    })}
                  </li>
                ))}
              </ul>
            )}
          </Card>
        </>
      ) : null}
    </AdminShell>
  );
}
