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
  listAdminTexts,
  listAdminThemes,
  STATUSES,
  textTitle,
  themeLabel,
} from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getStaffLevels } from '@/lib/reference';
import { withFilters } from '@/lib/admin-urls';
import { requireStaff } from '@/lib/staff';

/**
 * Liste des textes de lecture, tous statuts confondus.
 *
 * Une table depuis la phase F, comme les exercices et les leçons : les trois
 * listes se lisent de la même façon, donc elles se dessinent de la même façon.
 */
export const dynamic = 'force-dynamic';

export default async function AdminTextsPage({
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

  const [subjects, levels, themes, settings, texts] = await Promise.all([
    getActiveSubjects(client, locale),
    getStaffLevels(client, locale, t),
    listAdminThemes(client),
    getWorkflowSettings(client),
    listAdminTexts(client, { status, subjectCode, levelCode }),
  ]);

  const themeName = new Map(themes.map((theme) => [theme.slug, themeLabel(theme, locale)]));
  const levelName = new Map(levels.map((level) => [level.value, level.label]));
  const here = '/admin/textes';
  const anyOption = { value: '', label: t('admin.filter.any') };

  const columns = [
    { label: t('admin.table.title') },
    { label: t('admin.nav.themes') },
    { label: t('admin.level') },
    { label: t('admin.table.status') },
    { label: t('admin.table.updated') },
    { label: t('admin.table.actions') },
  ];

  const backTo = withFilters(here, { status, subjectCode, levelCode });

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="texts"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.texts.title')}</h1>
        </div>
        <Link className="ol-button ol-button--primary" href="/admin/textes/nouveau">
          {t('admin.texts.new')}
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

      <DataTable caption={t('admin.table.rows', { count: texts.length })} columns={columns}>
        {texts.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.texts.empty')}</EmptyRow>
        ) : (
          texts.map((text) => (
            <tr key={text.id}>
              <RowHead>{textTitle(text, locale)}</RowHead>
              <td>{themeName.get(text.themeSlug) ?? text.themeSlug}</td>
              <td>{levelName.get(text.levelCode) ?? text.levelCode}</td>
              <td>
                <StatusPill status={text.status} t={t} />
              </td>
              <td>{formatDate(new Date(text.updatedAt), locale)}</td>
              <td>
                <RowActions>
                  <Link href={`/admin/textes/${text.id}`}>{t('admin.action.edit')}</Link>
                  <Link href={`/admin/textes/${text.id}/historique`}>
                    {t('admin.action.history')}
                  </Link>
                  <StatusActions
                    entity="text"
                    id={text.id}
                    next={backTo}
                    status={text.status}
                    t={t}
                    transitions={allowedTransitions(text.status, role, settings)}
                  />
                </RowActions>
              </td>
            </tr>
          ))
        )}
      </DataTable>
    </AdminShell>
  );
}
