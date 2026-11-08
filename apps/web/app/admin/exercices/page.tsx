import Link from 'next/link';
import { formatDate } from '@over-learn/i18n';
import { StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, SelectField, Submit } from '@/components/ui';
import {
  allowedTransitions,
  getWorkflowSettings,
  isStatus,
  listExercises,
  readExerciseBody,
  STATUSES,
} from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { withFilters } from '@/lib/admin-urls';
import { requireStaff } from '@/lib/staff';

/**
 * Liste des exercices, tous statuts confondus.
 *
 * Les brouillons apparaissent ici et nulle part ailleurs : ce n'est pas la
 * requête qui les réserve à l'équipe, c'est la politique RLS
 * `exercises_write_staff`, qui couvre aussi le SELECT. La même requête, jouée
 * par un parent, ne rendrait que du contenu publié.
 *
 * Le filtre passe par l'URL et non par un état de composant : la page reste
 * partageable (« regarde les trois exercices en relecture »), et le bouton de
 * retour du navigateur fait ce qu'on attend.
 */
export const dynamic = 'force-dynamic';

export default async function AdminExercisesPage({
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

  const [subjects, levels, settings, exercises] = await Promise.all([
    getActiveSubjects(client, locale),
    getActiveLevels(client, locale),
    getWorkflowSettings(client),
    listExercises(client, { status, subjectCode, levelCode }),
  ]);

  const subjectLabel = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const levelLabel = new Map(levels.map((level) => [level.value, level.label]));

  const here = '/admin/exercices';
  const anyOption = { value: '', label: t('admin.filter.any') };

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="exercises"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.exercises.title')}</h1>
      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <nav className="ol-row">
        <Link className="ol-button ol-button--primary" href="/admin/exercices/nouveau">
          {t('admin.exercises.new')}
        </Link>
      </nav>

      <Card>
        <h2>{t('admin.filter.legend')}</h2>
        {/* GET et non une action serveur : un filtre n'écrit rien, et il doit
            rester dans l'URL. */}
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

      {exercises.length === 0 ? <p className="ol-muted">{t('admin.exercises.empty')}</p> : null}

      {exercises.map((exercise) => {
        const body = readExerciseBody(exercise.content, 'fr');
        const backTo = withFilters(here, { status, subjectCode, levelCode });

        return (
          <Card key={exercise.id}>
            <h2>{body?.prompt ?? exercise.id}</h2>
            <p className="ol-muted">{t(`admin.type.${exercise.type}`)}</p>
            <p className="ol-hint">
              {subjectLabel.get(exercise.subjectCode) ?? exercise.subjectCode}
            </p>
            <p className="ol-hint">{levelLabel.get(exercise.levelCode) ?? exercise.levelCode}</p>
            <StatusTag status={exercise.status} t={t} />
            <p className="ol-hint">
              {t('admin.updatedAt', { date: formatDate(new Date(exercise.updatedAt), locale) })}
            </p>

            <nav className="ol-row">
              <Link href={`/admin/exercices/${exercise.id}`}>{t('admin.action.edit')}</Link>
              <Link href={`/admin/exercices/${exercise.id}/historique`}>
                {t('admin.action.history')}
              </Link>
            </nav>

            <StatusActions
              entity="exercise"
              id={exercise.id}
              next={backTo}
              status={exercise.status}
              t={t}
              transitions={allowedTransitions(exercise.status, role, settings)}
            />
          </Card>
        );
      })}
    </AdminShell>
  );
}
