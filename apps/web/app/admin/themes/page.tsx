import Link from 'next/link';
import { PublishState, StatusActions } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import {
  DataTable,
  EmptyRow,
  Pill,
  RowActions,
  RowHead,
  StatusPill,
} from '@/components/admin-table';
import { Card, Checkbox, Field, FormStatus, Submit, TextArea } from '@/components/ui';
import {
  allowedTransitions,
  getWorkflowSettings,
  listAdminThemes,
  publishBlocker,
  type AdminTheme,
} from '@/lib/admin';
import { createThemeAction, updateThemeAction } from '@/app/admin/themes/actions';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * LES THÈMES : la liste, et un seul formulaire.
 *
 * Avant la phase F, cet écran ouvrait UN FORMULAIRE PAR THÈME, tous avec les
 * mêmes `name` et donc les mêmes `id` : `label`, `description`, `sort_order`.
 * Ce n'était pas un détail de présentation. Dans un document HTML, chaque
 * `<label for="label">` désigne le PREMIER champ qui porte cet identifiant :
 * cliquer sur « Nom » de la quatrième ligne mettait le curseur dans la
 * première, et un lecteur d'écran annonçait quatre fois le même champ. Les
 * écrans de matières et de badges avaient le même défaut.
 *
 * Maintenant : une table pour voir et ordonner, et UN formulaire ouvert par
 * `?modifier=<slug>` ou `?nouveau=1`. Le même parti pris que les formules
 * d'abonnement, pour la même raison.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/themes';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminThemesPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string; nouveau?: string }>;
}) {
  const { e, ok, modifier, nouveau } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [themes, settings] = await Promise.all([
    listAdminThemes(client),
    getWorkflowSettings(client),
  ]);

  const blockers = await Promise.all(
    themes.map((theme) => publishBlocker(client, 'theme', theme.slug)),
  );
  const blockerOf = new Map(themes.map((theme, index) => [theme.slug, blockers[index] ?? null]));

  const editing: AdminTheme | null = modifier
    ? (themes.find((theme) => theme.slug === modifier) ?? null)
    : null;
  const creating = nouveau === '1';

  const columns = [
    { label: t('admin.theme.label') },
    { label: t('admin.table.description') },
    { label: t('admin.table.order'), numeric: true },
    { label: t('admin.table.status') },
    { label: t('admin.table.actions') },
  ];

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
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.themes.title')}</h1>
          <p className="ol-prose">{t('admin.themes.intro')}</p>
        </div>
        <Link className="ol-button ol-button--primary" href={`${PAGE}?nouveau=1`}>
          {t('admin.themes.new')}
        </Link>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <DataTable caption={t('admin.table.rows', { count: themes.length })} columns={columns}>
        {themes.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.themes.empty')}</EmptyRow>
        ) : (
          themes.map((theme) => (
            <tr key={theme.slug}>
              <RowHead hint={theme.slug}>{lineFor(theme.label, 'fr')}</RowHead>
              <td>{lineFor(theme.description, 'fr')}</td>
              <td className="ol-table__num">{theme.sortOrder}</td>
              <td>
                <StatusPill status={theme.status} t={t} />
                {/* Un thème fermé n'est pas un thème dépublié : il reste en
                    ligne pour les textes qui le portent, mais il n'est plus
                    proposé. Les deux états se lisent donc côte à côte. */}
                {theme.isActive ? null : <Pill tone="off">{t('admin.table.inactive')}</Pill>}
              </td>
              <td>
                <RowActions>
                  <Link href={`${PAGE}?modifier=${encodeURIComponent(theme.slug)}`}>
                    {t('admin.action.edit')}
                  </Link>
                  <StatusActions
                    blocker={blockerOf.get(theme.slug) ?? null}
                    entity="theme"
                    id={theme.slug}
                    next={PAGE}
                    status={theme.status}
                    t={t}
                    transitions={allowedTransitions(theme.status, role, settings)}
                  />
                </RowActions>
              </td>
            </tr>
          ))
        )}
      </DataTable>

      {editing ? (
        <Card>
          <h2>{lineFor(editing.label, 'fr')}</h2>
          <p className="ol-hint">{editing.slug}</p>
          <PublishState blocker={blockerOf.get(editing.slug) ?? null} t={t} />

          <form action={updateThemeAction} className="ol-stack ol-stack--tight">
            <input name="slug" type="hidden" value={editing.slug} />
            <Field
              defaultValue={lineFor(editing.label, 'fr')}
              label={t('admin.theme.label')}
              name="label"
            />
            <TextArea
              defaultValue={lineFor(editing.description, 'fr')}
              label={t('admin.theme.description')}
              name="description"
              required={false}
              rows={2}
            />
            <Field
              defaultValue={String(editing.sortOrder)}
              inputMode="numeric"
              label={t('admin.theme.order')}
              name="sort_order"
            />
            <Checkbox
              defaultChecked={editing.isActive}
              label={t('admin.theme.active')}
              name="is_active"
            />
            <Submit label={t('common.save')} />
          </form>

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}

      {creating ? (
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

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
