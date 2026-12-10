import Link from 'next/link';
import { formatDate } from '@over-learn/i18n';
import { StatusActions } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import {
  DataTable,
  EmptyRow,
  RowActions,
  RowHead,
  StatusPill,
  Toolbar,
} from '@/components/admin-table';
import { FormStatus, SelectField, Submit } from '@/components/ui';
import {
  allowedTransitions,
  getWorkflowSettings,
  isStatus,
  lessonTitle,
  listAdminLessons,
  readLessonBody,
  STATUSES,
} from '@/lib/admin';
import { withFilters } from '@/lib/admin-urls';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getStaffLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/** Liste des leçons, tous statuts confondus. Même écran que les textes. */
export const dynamic = 'force-dynamic';

export default async function AdminLessonsPage({
  searchParams,
}: {
  searchParams: Promise<{
    statut?: string;
    matiere?: string;
    niveau?: string;
    e?: string;
    ok?: string;
  }>;
}) {
  const params = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const status = isStatus(params.statut) ? params.statut : undefined;
  const subjectCode = params.matiere || undefined;
  const levelCode = params.niveau || undefined;

  const [subjects, levels, settings, lessons] = await Promise.all([
    getActiveSubjects(client, locale),
    getStaffLevels(client, locale, t),
    getWorkflowSettings(client),
    listAdminLessons(client, { status, subjectCode, levelCode }),
  ]);

  const levelName = new Map(levels.map((level) => [level.value, level.label]));
  const subjectName = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const here = '/admin/lecons';
  const anyOption = { value: '', label: t('admin.filter.any') };
  const backTo = withFilters(here, { status, subjectCode, levelCode });

  const columns = [
    { label: t('admin.table.title') },
    { label: t('admin.subject') },
    { label: t('admin.level') },
    // Le nombre de sections EST le nombre de pages pour l'élève : c'est
    // l'information qui dit si la leçon est trop longue.
    { label: t('admin.table.sections'), numeric: true },
    { label: t('admin.table.status') },
    { label: t('admin.table.updated') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="lessons"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.lessons.title')}</h1>
        </div>
        <Link className="ol-button ol-button--primary" href="/admin/lecons/nouveau">
          {t('admin.lessons.new')}
        </Link>
      </header>

      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <Toolbar action={here} legend={t('admin.filter.legend')}>
        <SelectField
          defaultValue={status ?? ''}
          label={t('admin.filter.status')}
          name="statut"
          options={[
            anyOption,
            ...STATUSES.map((value) => ({ value, label: t(`admin.status.${value}`) })),
          ]}
          required={false}
        />
        <SelectField
          defaultValue={subjectCode ?? ''}
          label={t('admin.subject')}
          name="matiere"
          options={[
            anyOption,
            ...subjects.map((subject) => ({ value: subject.code, label: subject.label })),
          ]}
          required={false}
        />
        <SelectField
          defaultValue={levelCode ?? ''}
          label={t('admin.level')}
          name="niveau"
          options={[anyOption, ...levels]}
          required={false}
        />
        <Submit label={t('admin.filter.submit')} />
      </Toolbar>

      <DataTable caption={t('admin.table.rows', { count: lessons.length })} columns={columns}>
        {lessons.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.lessons.empty')}</EmptyRow>
        ) : (
          lessons.map((lesson) => {
            const body = readLessonBody(lesson.content, 'fr');
            return (
              <tr key={lesson.id}>
                <RowHead>{lessonTitle(lesson, locale)}</RowHead>
                <td>{subjectName.get(lesson.subjectCode) ?? lesson.subjectCode}</td>
                <td>{levelName.get(lesson.levelCode) ?? lesson.levelCode}</td>
                <td className="ol-table__num">{body?.sections.length ?? 0}</td>
                <td>
                  <StatusPill status={lesson.status} t={t} />
                </td>
                <td>{formatDate(new Date(lesson.updatedAt), locale)}</td>
                <td>
                  <RowActions>
                    <Link href={`/admin/lecons/${lesson.id}`}>{t('admin.action.edit')}</Link>
                    <Link href={`/admin/lecons/${lesson.id}/historique`}>
                      {t('admin.action.history')}
                    </Link>
                    <StatusActions
                      entity="lesson"
                      id={lesson.id}
                      next={backTo}
                      status={lesson.status}
                      t={t}
                      transitions={allowedTransitions(lesson.status, role, settings)}
                    />
                  </RowActions>
                </td>
              </tr>
            );
          })
        )}
      </DataTable>
    </AdminShell>
  );
}
