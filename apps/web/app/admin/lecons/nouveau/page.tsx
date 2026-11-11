import Link from 'next/link';
import { LessonForm } from '@/components/lesson-form';
import { lessonFormLabels } from '@/lib/admin-labels';
import { AdminShell } from '@/components/admin-shell';
import { FormStatus } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/**
 * Création d'une leçon. En brouillon, comme tout le reste : importer ou créer
 * n'est pas publier, et la relecture reste à faire.
 */
export const dynamic = 'force-dynamic';

export default async function NewLessonPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [subjects, levels] = await Promise.all([
    getActiveSubjects(client, locale),
    getActiveLevels(client, locale),
  ]);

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
      <h1>{t('admin.lesson.new.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <LessonForm
        defaults={{
          subjectCode: subjects[0]?.code ?? '',
          levelCode: levels[0]?.value ?? '',
          heading: '',
          body: null,
          publishAt: '',
        }}
        labels={lessonFormLabels(t, 0, state.timezone)}
        lang="fr"
        levels={levels}
        mode="create"
        subjects={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
      />

      <nav className="ol-row">
        <Link href="/admin/lecons">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
