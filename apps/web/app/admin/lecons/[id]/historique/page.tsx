import Link from 'next/link';
import { notFound } from 'next/navigation';
import { formatDateTime } from '@over-learn/i18n';
import { restoreRevisionAction } from '@/app/admin/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { getAdminLesson, lessonTitle, listRevisions, revisionPreview } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { listStaff } from '@/lib/pilotage';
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

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const lesson = await getAdminLesson(client, id);
  if (!lesson) notFound();

  const revisions = await listRevisions(client, 'lesson', id);

  // L'auteur est un identifiant en base. On le remplace par l'adresse quand
  // c'est un membre de l'équipe — c'est-à-dire presque toujours.
  const who = new Map((await listStaff(client)).map((member) => [member.userId, member.email]));
  const here = `/admin/lecons/${id}/historique`;

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="lessons"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.history.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{lessonTitle(lesson, locale)}</p>
      <p className="ol-muted">{t('admin.history.note')}</p>

      {revisions.length === 0 ? <p className="ol-muted">{t('admin.history.empty')}</p> : null}

      {revisions.map((revision) => (
        <Card key={revision.id}>
          <h2>{t('admin.history.revision', { n: revision.revision })}</h2>
          {/*
            L'HEURE, L'AUTEUR, ET UN APERÇU (recette du 11 novembre 2026,
            n° 12). La carte n'affichait qu'un numéro et une date : « Révision
            3 » ne dit rien de ce qu'on va remettre en place, et le bouton
            écrase le travail d'après. Deux versions enregistrées le même jour
            étaient même indiscernables.
          */}
          <p className="ol-hint">
            {t('admin.updatedAt', { date: formatDateTime(new Date(revision.changedAt), locale) })}
          </p>
          <p className="ol-hint">
            {t('admin.history.author', {
              who: revision.changedBy
                ? (who.get(revision.changedBy) ?? revision.changedBy)
                : t('admin.journal.system'),
            })}
          </p>
          {revisionPreview(revision.snapshot, locale) ? (
            <p className="ol-prose">{revisionPreview(revision.snapshot, locale)}</p>
          ) : null}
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
    </AdminShell>
  );
}
