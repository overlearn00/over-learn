import Link from 'next/link';
import { formatDate } from '@over-learn/i18n';
import { StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, SelectField, Submit } from '@/components/ui';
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
import { getActiveLevels } from '@/lib/reference';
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
    getActiveLevels(client, locale),
    getWorkflowSettings(client),
    listAdminLessons(client, { status, subjectCode, levelCode }),
  ]);

  const levelName = new Map(levels.map((level) => [level.value, level.label]));
  const subjectName = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const here = '/admin/lecons';
  const anyOption = { value: '', label: t('admin.filter.any') };
  const backTo = withFilters(here, { status, subjectCode, levelCode });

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
      <h1>{t('admin.lessons.title')}</h1>
      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <nav className="ol-row">
        <Link className="ol-button ol-button--primary" href="/admin/lecons/nouveau">
          {t('admin.lessons.new')}
        </Link>
      </nav>

      <Card>
        <h2>{t('admin.filter.legend')}</h2>
        <form action={here} className="ol-stack ol-stack--tight" method="get">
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
        </form>
      </Card>

      {lessons.length === 0 ? <p className="ol-muted">{t('admin.lessons.empty')}</p> : null}

      {lessons.map((lesson) => {
        const body = readLessonBody(lesson.content, 'fr');
        return (
          <Card key={lesson.id}>
            <h2>{lessonTitle(lesson, locale)}</h2>
            <p className="ol-muted">{subjectName.get(lesson.subjectCode) ?? lesson.subjectCode}</p>
            <p className="ol-hint">{levelName.get(lesson.levelCode) ?? lesson.levelCode}</p>
            {/* Le nombre de sections EST le nombre de pages pour l'élève :
                c'est l'information qui dit si la leçon est trop longue. */}
            <p className="ol-hint">
              {t('admin.lesson.section.count', { count: body?.sections.length ?? 0 })}
            </p>
            <StatusTag status={lesson.status} t={t} />
            <p className="ol-hint">
              {t('admin.updatedAt', { date: formatDate(new Date(lesson.updatedAt), locale) })}
            </p>

            <nav className="ol-row">
              <Link href={`/admin/lecons/${lesson.id}`}>{t('admin.action.edit')}</Link>
              <Link href={`/admin/lecons/${lesson.id}/historique`}>
                {t('admin.action.history')}
              </Link>
            </nav>

            <StatusActions
              entity="lesson"
              id={lesson.id}
              next={backTo}
              status={lesson.status}
              t={t}
              transitions={allowedTransitions(lesson.status, role, settings)}
            />
          </Card>
        );
      })}
    </AdminShell>
  );
}
