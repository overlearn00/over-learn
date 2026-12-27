import Link from 'next/link';
import { notFound } from 'next/navigation';
import { DeleteAction, PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { LessonForm } from '@/components/lesson-form';
import { lessonFormLabels } from '@/lib/admin-labels';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import {
  allowedTransitions,
  deleteBlocker,
  EDIT_LANGS,
  getAdminLesson,
  getWorkflowSettings,
  isEditLang,
  lessonTitle,
  publishBlocker,
  readLessonBody,
} from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { toLocalInput } from '@/lib/publish-at';
import { getStaffLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/** Modification d'une leçon, une langue à la fois (ADR 0025). */
export const dynamic = 'force-dynamic';

/**
 * Identifiant du motif de non-publication.
 *
 * Une seule valeur, parce qu'un écran de modification ne montre qu'un élément :
 * le bouton « Publier » grisé désigne la phrase déjà affichée plus haut, au
 * lieu de la répéter.
 */
const BLOCKED = 'publication-bloquee';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function EditLessonPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ lang?: string; e?: string; ok?: string }>;
}) {
  const { id } = await params;
  const query = await searchParams;
  const lang = isEditLang(query.lang) ? query.lang : 'fr';

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const lesson = await getAdminLesson(client, id);
  if (!lesson) notFound();

  const [blocker, removable, settings, subjects, levels] = await Promise.all([
    publishBlocker(client, 'lesson', id),
    deleteBlocker(client, 'lesson', id),
    getWorkflowSettings(client),
    getActiveSubjects(client, locale),
    getStaffLevels(client, locale, t),
  ]);

  const here = `/admin/lecons/${id}`;
  // Le contenu dans la langue éditée : le formulaire et le compte de sections
  // doivent parler de la MÊME langue.
  const editedBody = readLessonBody(lesson.content, lang);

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
      <h1>{t('admin.lesson.edit.title')}</h1>

      <Card>
        <h2>{lessonTitle(lesson, locale)}</h2>
        <StatusTag status={lesson.status} t={t} />
        {/* Le motif vient de la base, calculé par la même fonction que la garde
            d'écriture : l'écran ne peut pas annoncer « prêt à publier » sur une
            leçon que l'écriture refusera. */}
        <PublishState blocker={blocker} id={BLOCKED} t={t} />
        <StatusActions
          blocker={blocker}
          entity="lesson"
          id={id}
          reasonId={BLOCKED}
          next={here}
          status={lesson.status}
          t={t}
          transitions={allowedTransitions(lesson.status, role, settings)}
        />
        <DeleteAction
          blocker={removable}
          entity="lesson"
          id={id}
          next="/admin/lecons"
          t={t}
          target={lessonTitle(lesson, locale)}
        />
      </Card>

      <nav className="ol-row">
        {EDIT_LANGS.map((code) => (
          <Link
            href={`${here}?lang=${code}`}
            key={code}
            {...(code === lang ? { 'aria-current': 'page' as const } : {})}
          >
            {t(`admin.lang.${code}`)}
          </Link>
        ))}
      </nav>

      <LessonForm
        defaults={{
          id,
          subjectCode: lesson.subjectCode,
          levelCode: lesson.levelCode,
          heading: lineFor(lesson.title, lang),
          body: editedBody,
          publishAt: toLocalInput(lesson.publishAt, state.timezone),
        }}
        labels={lessonFormLabels(t, editedBody?.sections.length ?? 0, state.timezone)}
        notice={noticeFrom(t, query.e, query.ok)}
        lang={lang}
        levels={levels}
        mode="update"
        subjects={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
      />

      <nav className="ol-row">
        <Link href={`${here}/historique`}>{t('admin.action.history')}</Link>
        <Link href="/admin/lecons">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
