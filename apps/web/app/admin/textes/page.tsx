import Link from 'next/link';
import { formatDate } from '@over-learn/i18n';
import { StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus, SelectField, Submit } from '@/components/ui';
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
import { getActiveLevels } from '@/lib/reference';
import { withFilters } from '@/lib/admin-urls';
import { requireStaff } from '@/lib/staff';

/** Liste des textes de lecture, tous statuts confondus. */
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
    getActiveLevels(client, locale),
    listAdminThemes(client),
    getWorkflowSettings(client),
    listAdminTexts(client, { status, subjectCode, levelCode }),
  ]);

  const themeName = new Map(themes.map((theme) => [theme.slug, themeLabel(theme, locale)]));
  const levelName = new Map(levels.map((level) => [level.value, level.label]));
  const here = '/admin/textes';
  const anyOption = { value: '', label: t('admin.filter.any') };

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
      <h1>{t('admin.texts.title')}</h1>
      <FormStatus errorKey={params.e} successKey={params.ok} t={t} />

      <nav className="ol-row">
        <Link className="ol-button ol-button--primary" href="/admin/textes/nouveau">
          {t('admin.texts.new')}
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

      {texts.length === 0 ? <p className="ol-muted">{t('admin.texts.empty')}</p> : null}

      {texts.map((text) => (
        <Card key={text.id}>
          <h2>{textTitle(text, locale)}</h2>
          <p className="ol-muted">{themeName.get(text.themeSlug) ?? text.themeSlug}</p>
          <p className="ol-hint">{levelName.get(text.levelCode) ?? text.levelCode}</p>
          <StatusTag status={text.status} t={t} />
          <p className="ol-hint">
            {t('admin.updatedAt', { date: formatDate(new Date(text.updatedAt), locale) })}
          </p>

          <nav className="ol-row">
            <Link href={`/admin/textes/${text.id}`}>{t('admin.action.edit')}</Link>
            <Link href={`/admin/textes/${text.id}/historique`}>{t('admin.action.history')}</Link>
          </nav>

          <StatusActions
            entity="text"
            id={text.id}
            next={backTo}
            status={text.status}
            t={t}
            transitions={allowedTransitions(text.status, role, settings)}
          />
        </Card>
      ))}
    </AdminShell>
  );
}
