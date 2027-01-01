import type { Metadata } from 'next';
import Link from 'next/link';
import { formatDateTime } from '@over-learn/i18n';
import type { Translator } from '@over-learn/i18n';
import { DataTable, EmptyRow, RowHead } from '@/components/admin-table';
import { AdminShell } from '@/components/admin-shell';
import { closeBillingAlertAction } from '@/app/admin/actions';
import { Card, FormStatus, Submit } from '@/components/ui';
import { contentTotals, statusCounts, type StatusCount } from '@/lib/admin';
import { getCoverage, type Coverage } from '@/lib/coverage';
import { getPage } from '@/lib/i18n';
import { auditSubject, listAuditLog, listBillingAlerts, listStaff } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';
import { pageMetadata } from '@/lib/metadata';

/**
 * TABLEAU DE BORD DE L'ÉQUIPE.
 *
 * Il répondait à une seule question — combien d'éléments par statut — et c'est
 * utile : qu'est-ce qui attend une relecture. Mais ce n'est pas la question qui
 * décide du travail de la semaine. Celle-là est : OÙ N'Y A-T-IL RIEN ?
 *
 * Quatre blocs, dans l'ordre où on les lit en arrivant :
 *
 *  1. QUATRE TUILES. Publié, en relecture, brouillons, cases vides. Un refus de
 *     comptage s'affiche comme tel (« non disponible ») et jamais comme un zéro
 *     — la leçon de la revue de la phase D.
 *  2. LA GRILLE matière × niveau. Une case vide est un élève qui ouvre son
 *     application et ne trouve rien ; rien dans l'administration ne le disait.
 *     Elle est calculée en base (`content_coverage()`), donc iOS et Android
 *     auront le même écran avec le même appel.
 *  3. LES ACTIONS RAPIDES, parce que la réponse à une case vide est toujours
 *     « écrire quelque chose », et qu'il ne faut pas traverser trois écrans
 *     pour commencer.
 *  4. LES DERNIÈRES ACTIONS, pour les administrateurs seulement : le journal
 *     n'est lisible que par eux (politique `admin_audit_log_read_admin`), et
 *     afficher un bloc vide à un éditeur lui ferait croire que rien ne s'est
 *     passé.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('admin.title');
}

const ACTIVITY_SHOWN = 8;

export default async function AdminHomePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [totals, coverage, exercises, texts, lessons, activity, members, billing] =
    await Promise.all([
      contentTotals(client),
      getCoverage(client, locale),
      statusCounts(client, 'exercises'),
      statusCounts(client, 'texts'),
      statusCounts(client, 'lessons'),
      role === 'admin' ? listAuditLog(client, ACTIVITY_SHOWN) : Promise.resolve([]),
      role === 'admin' ? listStaff(client) : Promise.resolve([]),
      role === 'admin' ? listBillingAlerts(client) : Promise.resolve([]),
    ]);

  const who = new Map(members.map((member) => [member.userId, member.email]));
  const number = (value: number | null): string =>
    value === null ? t('admin.home.kpi.unavailable') : new Intl.NumberFormat(locale).format(value);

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
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.title')}</h1>
          <p className="ol-prose">{t('admin.intro')}</p>
        </div>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      {/* Seulement s'il y a quelque chose à faire : un encart toujours vide ne se
          lit plus le jour où il ne l'est pas. */}
      {billing.length > 0 ? (
        <Card>
          <h2>{t('admin.billing.alerts.title')}</h2>
          <p className="ol-prose">{t('admin.billing.alerts.intro')}</p>
          <ul className="ol-list">
            {billing.map((alert) => (
              <li className="ol-alert ol-alert--error" key={`${alert.kind}:${alert.reference}`}>
                {t(`admin.billing.alert.${alert.kind}`, { reference: alert.reference })}
                {alert.id ? (
                  <form action={closeBillingAlertAction}>
                    <input name="id" type="hidden" value={alert.id} />
                    <Submit label={t('admin.billing.alert.close')} />
                  </form>
                ) : null}
              </li>
            ))}
          </ul>
        </Card>
      ) : null}

      {/* ------------------------------------------------------- les tuiles */}
      <ul className="ol-kpi-row">
        <li className="ol-kpi">
          <span className="ol-kpi__value">{number(totals.published)}</span>
          <span className="ol-kpi__label">{t('admin.home.kpi.published')}</span>
        </li>
        <li className="ol-kpi">
          <span className="ol-kpi__value">{number(totals.review)}</span>
          <span className="ol-kpi__label">{t('admin.home.kpi.review')}</span>
        </li>
        <li className="ol-kpi">
          <span className="ol-kpi__value">{number(totals.draft)}</span>
          <span className="ol-kpi__label">{t('admin.home.kpi.draft')}</span>
        </li>
        <li className="ol-kpi">
          <span className="ol-kpi__value">
            {coverage.unavailable ? t('admin.home.kpi.unavailable') : number(coverage.gaps)}
          </span>
          <span className="ol-kpi__label">{t('admin.home.kpi.gaps')}</span>
        </li>
      </ul>

      {/* -------------------------------------------------------- la grille */}
      <section className="ol-stack ol-stack--tight">
        <h2>{t('admin.home.coverage.title')}</h2>
        <p className="ol-prose">{t('admin.home.coverage.intro')}</p>
        <CoverageTable coverage={coverage} t={t} />
      </section>

      {/* ------------------------------------------- le détail, par table */}
      <section className="ol-stack ol-stack--tight">
        <div className="ol-grid">
          <Card>
            <h2>{t('admin.counts.exercises')}</h2>
            <StatusList counts={exercises} href="/admin/exercices" t={t} />
          </Card>

          <Card>
            <h2>{t('admin.counts.texts')}</h2>
            <StatusList counts={texts} href="/admin/textes" t={t} />
          </Card>

          <Card>
            <h2>{t('admin.lessons.title')}</h2>
            <StatusList counts={lessons} href="/admin/lecons" t={t} />
          </Card>
        </div>
      </section>

      {/* ------------------------------------------------ actions rapides */}
      <section className="ol-stack ol-stack--tight">
        <h2>{t('admin.home.quick.title')}</h2>
        <nav className="ol-row">
          <Link className="ol-button ol-button--primary" href="/admin/exercices/nouveau">
            {t('admin.exercises.new')}
          </Link>
          <Link className="ol-button" href="/admin/textes/nouveau">
            {t('admin.texts.new')}
          </Link>
          <Link className="ol-button" href="/admin/lecons/nouveau">
            {t('admin.lessons.new')}
          </Link>
          <Link className="ol-button" href="/admin/import">
            {t('admin.nav.import')}
          </Link>
          <Link className="ol-button" href="/admin/site">
            {t('admin.nav.site')}
          </Link>
        </nav>
      </section>

      {/* ------------------------------------------------ dernières actions */}
      {role === 'admin' ? (
        <section className="ol-stack ol-stack--tight">
          <h2>{t('admin.home.activity.title')}</h2>
          <DataTable
            caption={t('admin.table.rows', { count: activity.length })}
            columns={[
              { label: t('admin.table.what') },
              { label: t('admin.table.who') },
              { label: t('admin.table.when') },
            ]}
          >
            {activity.length === 0 ? (
              <EmptyRow columns={3}>{t('admin.home.activity.empty')}</EmptyRow>
            ) : (
              activity.map((entry) => (
                <tr key={entry.id}>
                  <RowHead hint={auditSubject(entry)}>
                    {t(`admin.journal.action.${entry.action}`)}
                  </RowHead>
                  <td>
                    {entry.actorId
                      ? (who.get(entry.actorId) ?? entry.actorId)
                      : t('admin.journal.system')}
                  </td>
                  <td>{formatDateTime(new Date(entry.occurredAt), locale)}</td>
                </tr>
              ))
            )}
          </DataTable>
          <p>
            <Link href="/admin/journal">{t('admin.home.activity.more')}</Link>
          </p>
        </section>
      ) : null}
    </AdminShell>
  );
}

/**
 * LA GRILLE DE COUVERTURE.
 *
 * Une vraie table : les niveaux en colonnes, les matières en rangées. Chaque
 * case dit ce qui est publié, et ce qui attend. Une case sans rien de publié
 * porte le mot « Rien de publié » — jamais la couleur seule, règle de la
 * charte et condition de l'accessibilité.
 */
function CoverageTable({ coverage, t }: { coverage: Coverage; t: Translator }) {
  if (coverage.unavailable) {
    return <p className="ol-alert ol-alert--info">{t('admin.home.kpi.unavailable')}</p>;
  }

  const columns = [
    { label: t('admin.subject') },
    ...coverage.levels.map((level) => ({ label: level.label })),
  ];

  return (
    <>
      <DataTable
        caption={t('admin.home.coverage.gaps', { count: coverage.gaps })}
        columns={columns}
      >
        {coverage.rows.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.home.coverage.none')}</EmptyRow>
        ) : (
          coverage.rows.map((row) => (
            <tr key={row.subjectCode}>
              <RowHead>{row.subjectLabel}</RowHead>
              {row.cells.map((cell) => {
                const published = cell.publishedExercises + cell.publishedResources;
                return (
                  <td key={cell.levelCode}>
                    <span className="ol-matrix__cell">
                      {published === 0 ? (
                        <span className="ol-matrix__gap">{t('admin.home.coverage.none')}</span>
                      ) : (
                        <>
                          <span>
                            {t('admin.home.coverage.exercises', {
                              count: cell.publishedExercises,
                            })}
                          </span>
                          <span>
                            {t('admin.home.coverage.resources', {
                              count: cell.publishedResources,
                            })}
                          </span>
                        </>
                      )}
                      {cell.waiting > 0 ? (
                        <span className="ol-hint">
                          {t('admin.home.coverage.waiting', { count: cell.waiting })}
                        </span>
                      ) : null}
                    </span>
                  </td>
                );
              })}
            </tr>
          ))
        )}
      </DataTable>
    </>
  );
}

/**
 * La liste « un statut, un nombre ».
 *
 * Un comptage refusé par la base s'affiche comme TEL (« nombre indisponible »)
 * et non comme un zéro. C'est exactement ce qui a trompé la revue de la phase
 * D : quatre exercices existaient, le tableau de bord annonçait zéro, et rien
 * ne disait que la question n'avait pas eu de réponse.
 */
function StatusList({ counts, href, t }: { counts: StatusCount[]; href: string; t: Translator }) {
  return (
    <ul className="ol-list">
      {counts.map((row) => (
        <li key={row.status}>
          <Link href={`${href}?statut=${row.status}`}>
            {row.count === null
              ? t('admin.counts.unavailable', { label: t(`admin.status.${row.status}`) })
              : t('admin.counts.value', {
                  label: t(`admin.status.${row.status}`),
                  count: row.count,
                })}
          </Link>
        </li>
      ))}
    </ul>
  );
}
