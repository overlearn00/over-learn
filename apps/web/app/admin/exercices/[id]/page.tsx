import Link from 'next/link';
import { notFound } from 'next/navigation';
import { DeleteAction, PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { ExerciseForm } from '@/components/exercise-form';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import {
  allowedTransitions,
  choiceFields,
  EDIT_LANGS,
  getAdminText,
  getExercise,
  getExerciseAnswer,
  deleteBlocker,
  exerciseIsUntouched,
  getWorkflowSettings,
  isEditLang,
  listAdminTexts,
  publishBlocker,
  readExerciseBody,
  textTitle,
} from '@/lib/admin';
import { exerciseFormLabels } from '@/lib/admin-labels';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { toLocalInput } from '@/lib/publish-at';
import { getStaffLevels, getStaffSubjects, subjectChoices } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/**
 * Modification d'un exercice.
 *
 * L'écran annonce le motif de non-publication AVANT le clic, et ce motif vient
 * de la base : c'est la même fonction que celle appelée par la garde
 * d'écriture. Un écran qui calculerait ce motif lui-même finirait par dire
 * « prêt à publier » sur un élément que la base refuse.
 */
export const dynamic = 'force-dynamic';

/**
 * Identifiant du motif de non-publication.
 *
 * Une seule valeur, parce qu'un écran de modification ne montre qu'un élément :
 * le bouton « Publier » grisé désigne la phrase déjà affichée plus haut, au
 * lieu de la répéter.
 */
const BLOCKED = 'publication-bloquee';

export default async function EditExercisePage({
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

  const exercise = await getExercise(client, id);
  if (!exercise) notFound();

  const [answer, blocker, removable, untouched, settings, subjects, levels, texts] =
    await Promise.all([
      getExerciseAnswer(client, id),
      publishBlocker(client, 'exercise', id),
      deleteBlocker(client, 'exercise', id),
      exerciseIsUntouched(client, id),
      getWorkflowSettings(client),
      getStaffSubjects(client, locale),
      getStaffLevels(client, locale, t),
      listAdminTexts(client, {}),
    ]);

  // La liste des textes s'arrête à deux cents : le texte lié peut ne pas y être.
  const linked =
    exercise.textId && !texts.some((text) => text.id === exercise.textId)
      ? await getAdminText(client, exercise.textId)
      : null;

  const body = readExerciseBody(exercise.content, lang);
  const here = `/admin/exercices/${id}`;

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
      <h1>{t('admin.exercise.edit.title')}</h1>

      <Card>
        <h2>{t(`admin.type.${exercise.type}`)}</h2>
        <StatusTag status={exercise.status} t={t} />
        <PublishState blocker={blocker} id={BLOCKED} t={t} />
        <StatusActions
          blocker={blocker}
          entity="exercise"
          id={id}
          reasonId={BLOCKED}
          next={here}
          status={exercise.status}
          t={t}
          transitions={allowedTransitions(exercise.status, role, settings)}
        />
        <nav className="ol-row">
          <Link href={`${here}/historique`}>{t('admin.action.history')}</Link>
        </nav>
        {/* Supprimer n'est offert que pour un brouillon qui n'a servi à
            personne. Ailleurs, le bouton est inerte et dit pourquoi. */}
        <DeleteAction
          blocker={removable}
          entity="exercise"
          id={id}
          next="/admin/exercices"
          t={t}
          target={readExerciseBody(exercise.content, 'fr')?.prompt || exercise.id}
        />
      </Card>

      <Card>
        <h2>{t('admin.lang.legend')}</h2>
        <nav className="ol-row">
          {EDIT_LANGS.map((code) => (
            <Link href={`${here}?lang=${code}`} key={code}>
              {t(`admin.lang.${code}`)}
            </Link>
          ))}
        </nav>
        {body ? null : <p className="ol-alert ol-alert--info">{t('admin.lang.missing')}</p>}
      </Card>

      <Card>
        <ExerciseForm
          answer={answer}
          canChangeType={untouched}
          defaults={{
            id,
            type: exercise.type,
            subjectCode: exercise.subjectCode,
            levelCode: exercise.levelCode,
            textId: exercise.textId,
            body,
            choices: choiceFields(exercise.content, lang),
            publishAt: toLocalInput(exercise.publishAt, state.timezone),
          }}
          labels={exerciseFormLabels(t, state.timezone)}
          notice={noticeFrom(t, query.e, query.ok)}
          lang={lang}
          levels={levels}
          mode="update"
          subjects={subjectChoices(subjects, exercise.subjectCode)}
          texts={[...texts, ...(linked ? [linked] : [])].map((text) => ({
            value: text.id,
            label: textTitle(text, locale),
          }))}
        />
      </Card>

      <nav className="ol-row">
        <Link href="/admin/exercices">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
