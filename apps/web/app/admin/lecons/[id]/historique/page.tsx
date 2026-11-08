import Link from 'next/link';
import { notFound } from 'next/navigation';
import { formatDate } from '@over-learn/i18n';
import { restoreRevisionAction } from '@/app/admin/actions';
import { AdminNav } from '@/components/admin-nav';
import { Shell } from '@/components/shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { getAdminLesson, lessonTitle, listRevisions } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/** Historique d'une leçon, avec restauration. Même écran que pour un texte. */
export const dynamic = 'force-dynamic';

export default async function LessonHistoryPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { id } = await params;
  const { e, ok } = await searchParams;

  const { client, state } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const lesson = await getAdminLesson(client, id);
  if (!lesson) notFound();

  const revisions = await listRevisions(client, 'lesson', id);
  const here = `/admin/lecons/${id}/historique`;

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('admin.history.title')}</h1>
      <AdminNav t={t} />

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{lessonTitle(lesson, locale)}</p>
      <p className="ol-muted">{t('admin.history.note')}</p>

      {revisions.length === 0 ? <p className="ol-muted">{t('admin.history.empty')}</p> : null}

      {revisions.map((revision) => (
        <Card key={revision.id}>
          <h2>{t('admin.history.revision', { n: revision.revision })}</h2>
          <p className="ol-hint">
            {t('admin.updatedAt', { date: formatDate(new Date(revision.changedAt), locale) })}
          </p>
          <form action={restoreRevisionAction}>
            <input name="entity" type="hidden" value="lesson" />
            <input name="id" type="hidden" value={id} />
            <input name="revision" type="hidden" value={revision.revision} />
            <input name="next" type="hidden" value={here} />
            <Submit label={t('admin.history.restore')} />
          </form>
        </Card>
      ))}

      <nav className="ol-row">
        <Link href={`/admin/lecons/${id}`}>{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
