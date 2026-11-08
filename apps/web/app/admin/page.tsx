import Link from 'next/link';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus } from '@/components/ui';
import { statusCounts } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * Tableau de bord de l'équipe.
 *
 * Ce qu'il montre, et pourquoi : le nombre d'éléments PAR STATUT. C'est la
 * seule question qu'on se pose en arrivant — qu'est-ce qui attend une
 * relecture, et qu'est-ce qui est encore en brouillon. Un compteur global
 * « 42 exercices » ne dirait rien de ce qu'il reste à faire.
 */
export const dynamic = 'force-dynamic';

export default async function AdminHomePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [exercises, texts] = await Promise.all([
    statusCounts(client, 'exercises'),
    statusCounts(client, 'texts'),
  ]);

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="home"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.title')}</h1>
      <p className="ol-muted">{t('admin.intro')}</p>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <div className="ol-grid">
        <Card>
          <h2>{t('admin.counts.exercises')}</h2>
          <ul className="ol-list">
            {exercises.map((row) => (
              <li key={row.status}>
                <Link href={`/admin/exercices?statut=${row.status}`}>
                  {t('admin.counts.value', {
                    label: t(`admin.status.${row.status}`),
                    count: row.count,
                  })}
                </Link>
              </li>
            ))}
          </ul>
        </Card>

        <Card>
          <h2>{t('admin.counts.texts')}</h2>
          <ul className="ol-list">
            {texts.map((row) => (
              <li key={row.status}>
                <Link href={`/admin/textes?statut=${row.status}`}>
                  {t('admin.counts.value', {
                    label: t(`admin.status.${row.status}`),
                    count: row.count,
                  })}
                </Link>
              </li>
            ))}
          </ul>
        </Card>
      </div>
    </AdminShell>
  );
}
