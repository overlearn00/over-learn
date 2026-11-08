import Link from 'next/link';
import { notFound } from 'next/navigation';
import { formatDate } from '@over-learn/i18n';
import { restoreRevisionAction } from '@/app/admin/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { getAdminText, listRevisions, textTitle } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/** Historique d'un texte de lecture, avec restauration. */
export const dynamic = 'force-dynamic';

export default async function TextHistoryPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { id } = await params;
  const { e, ok } = await searchParams;

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const text = await getAdminText(client, id);
  if (!text) notFound();

  const revisions = await listRevisions(client, 'text', id);
  const here = `/admin/textes/${id}/historique`;

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="texts"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.history.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{textTitle(text, locale)}</p>
      <p className="ol-muted">{t('admin.history.note')}</p>

      {revisions.length === 0 ? <p className="ol-muted">{t('admin.history.empty')}</p> : null}

      {revisions.map((revision) => (
        <Card key={revision.id}>
          <h2>{t('admin.history.revision', { n: revision.revision })}</h2>
          <p className="ol-hint">
            {t('admin.updatedAt', { date: formatDate(new Date(revision.changedAt), locale) })}
          </p>
          <form action={restoreRevisionAction}>
            <input name="entity" type="hidden" value="text" />
            <input name="id" type="hidden" value={id} />
            <input name="revision" type="hidden" value={revision.revision} />
            <input name="next" type="hidden" value={here} />
            <Submit label={t('admin.history.restore')} />
          </form>
        </Card>
      ))}

      <nav className="ol-row">
        <Link href={`/admin/textes/${id}`}>{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
