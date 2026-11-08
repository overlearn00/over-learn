import Link from 'next/link';
import { AdminNav } from '@/components/admin-nav';
import { LessonForm } from '@/components/lesson-form';
import { Shell } from '@/components/shell';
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
  const { client, state } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [subjects, levels] = await Promise.all([
    getActiveSubjects(client, locale),
    getActiveLevels(client, locale),
  ]);

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('admin.lesson.new.title')}</h1>
      <AdminNav t={t} />

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <LessonForm
        defaults={{ subjectCode: '', levelCode: '', heading: '', body: null }}
        lang="fr"
        levels={levels}
        mode="create"
        subjects={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
        t={t}
      />

      <nav className="ol-row">
        <Link href="/admin/lecons">{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
