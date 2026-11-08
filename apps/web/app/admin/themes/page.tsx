import { PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, Checkbox, Field, FormStatus, Submit, TextArea } from '@/components/ui';
import {
  allowedTransitions,
  getWorkflowSettings,
  listAdminThemes,
  publishBlocker,
} from '@/lib/admin';
import { createThemeAction, updateThemeAction } from '@/app/admin/themes/actions';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * Thèmes : liste, modification en ligne, création.
 *
 * Pas d'écran de détail séparé. Un thème tient en quatre champs, et l'intérêt
 * de cet écran est justement de voir toute la liste d'un coup pour en régler
 * l'ordre — ce qu'une succession de pages de détail interdirait.
 */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminThemesPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [themes, settings] = await Promise.all([
    listAdminThemes(client),
    getWorkflowSettings(client),
  ]);

  const blockers = await Promise.all(
    themes.map((theme) => publishBlocker(client, 'theme', theme.slug)),
  );

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="themes"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.themes.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.themes.intro')}</p>

      {themes.length === 0 ? <p className="ol-muted">{t('admin.themes.empty')}</p> : null}

      {themes.map((theme, index) => (
        <Card key={theme.slug}>
          <h2>{lineFor(theme.label, 'fr')}</h2>
          <p className="ol-hint">{theme.slug}</p>
          <StatusTag status={theme.status} t={t} />
          <PublishState blocker={blockers[index] ?? null} t={t} />

          <form action={updateThemeAction} className="ol-stack ol-stack--tight">
            <input name="slug" type="hidden" value={theme.slug} />
            <Field
              defaultValue={lineFor(theme.label, 'fr')}
              label={t('admin.theme.label')}
              name="label"
            />
            <TextArea
              defaultValue={lineFor(theme.description, 'fr')}
              label={t('admin.theme.description')}
              name="description"
              required={false}
              rows={2}
            />
            <Field
              defaultValue={String(theme.sortOrder)}
              inputMode="numeric"
              label={t('admin.theme.order')}
              name="sort_order"
            />
            <Checkbox
              defaultChecked={theme.isActive}
              label={t('admin.theme.active')}
              name="is_active"
            />
            <Submit label={t('common.save')} />
          </form>

          <StatusActions
            entity="theme"
            id={theme.slug}
            next="/admin/themes"
            status={theme.status}
            t={t}
            transitions={allowedTransitions(theme.status, role, settings)}
          />
        </Card>
      ))}

      <Card>
        <h2>{t('admin.themes.new')}</h2>
        <form action={createThemeAction} className="ol-stack ol-stack--tight">
          <Field autoComplete="off" label={t('admin.theme.slug')} name="slug" />
          <Field label={t('admin.theme.label')} name="label" />
          <TextArea
            label={t('admin.theme.description')}
            name="description"
            required={false}
            rows={2}
          />
          <Field
            defaultValue="0"
            inputMode="numeric"
            label={t('admin.theme.order')}
            name="sort_order"
          />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>
    </AdminShell>
  );
}
