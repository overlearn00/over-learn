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
  listExercises,
  readExerciseBody,
  STATUSES,
} from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getStaffLevels } from '@/lib/reference';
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
 *
 * UNE TABLE DEPUIS LA PHASE F, et non une pile de cartes. Sur quarante
 * exercices, la pile faisait quarante écrans de haut et comparer deux lignes
 * demandait de défiler entre les deux. Les colonnes alignent, donc elles
 * comparent : on voit d'un coup ce qui est en relecture et ce qui n'a pas bougé
 * depuis trois semaines.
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
    getStaffLevels(client, locale, t),
    getWorkflowSettings(client),
    listExercises(client, { status, subjectCode, levelCode }),
  ]);

  const subjectLabel = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const levelLabel = new Map(levels.map((level) => [level.value, level.label]));

  const here = '/admin/exercices';
  const anyOption = { value: '', label: t('admin.filter.any') };

  const columns = [
    { label: t('admin.table.title') },
    { label: t('admin.table.type') },
    { label: t('admin.subject') },
    { label: t('admin.level') },
    { label: t('admin.table.status') },
    { label: t('admin.table.updated') },
    { label: t('admin.table.actions') },
  ];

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
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.exercises.title')}</h1>
        </div>
        <Link className="ol-button ol-button--primary" href="/admin/exercices/nouveau">
          {t('admin.exercises.new')}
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

      <DataTable caption={t('admin.table.rows', { count: exercises.length })} columns={columns}>
        {exercises.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.exercises.empty')}</EmptyRow>
        ) : (
          exercises.map((exercise) => {
            const body = readExerciseBody(exercise.content, 'fr');
            const backTo = withFilters(here, { status, subjectCode, levelCode });

            return (
              <tr key={exercise.id}>
                <RowHead>{body?.prompt ?? exercise.id}</RowHead>
                <td>{t(`admin.type.${exercise.type}`)}</td>
                <td>{subjectLabel.get(exercise.subjectCode) ?? exercise.subjectCode}</td>
                <td>{levelLabel.get(exercise.levelCode) ?? exercise.levelCode}</td>
                <td>
                  <StatusPill status={exercise.status} t={t} />
                </td>
                <td>{formatDate(new Date(exercise.updatedAt), locale)}</td>
                <td>
                  <RowActions>
                    <Link href={`/admin/exercices/${exercise.id}`}>{t('admin.action.edit')}</Link>
                    <Link href={`/admin/exercices/${exercise.id}/historique`}>
                      {t('admin.action.history')}
                    </Link>
                    <StatusActions
                      entity="exercise"
                      id={exercise.id}
                      next={backTo}
                      status={exercise.status}
                      t={t}
                      transitions={allowedTransitions(exercise.status, role, settings)}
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
