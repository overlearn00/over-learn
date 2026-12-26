import Link from 'next/link';
import { ExerciseForm } from '@/components/exercise-form';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import { choiceFields, listAdminTexts, textTitle } from '@/lib/admin';
import { exerciseFormLabels } from '@/lib/admin-labels';
import { getActiveSubjects } from '@/lib/content';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { getStaffLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/**
 * Création d'un exercice.
 *
 * Toujours en brouillon, sans choix de statut : publier est un geste à part,
 * qui passe par la garde de la base. Un formulaire qui proposerait « créer et
 * publier » ferait sauter la relecture sans le dire.
 */
export const dynamic = 'force-dynamic';

export default async function NewExercisePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [subjects, levels, texts] = await Promise.all([
    getActiveSubjects(client, locale),
    getStaffLevels(client, locale, t),
    listAdminTexts(client, {}),
  ]);

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="exercises"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.exercise.new.title')}</h1>

      <Card>
        <ExerciseForm
          answer={null}
          defaults={{
            type: 'reformulation',
            subjectCode: subjects[0]?.code ?? '',
            levelCode: levels[0]?.value ?? '',
            textId: null,
            body: null,
            choices: choiceFields(null, 'fr'),
            publishAt: '',
          }}
          labels={exerciseFormLabels(t, state.timezone)}
          notice={noticeFrom(t, e, ok)}
          lang="fr"
          levels={levels}
          mode="create"
          subjects={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
          texts={texts.map((text) => ({ value: text.id, label: textTitle(text, locale) }))}
        />
      </Card>

      <nav className="ol-row">
        <Link href="/admin/exercices">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
