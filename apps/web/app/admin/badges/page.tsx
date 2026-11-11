import Link from 'next/link';
import { createBadgeAction, updateBadgeAction } from '@/app/admin/badges/actions';
import { PublishState, StatusActions } from '@/components/admin-nav';
import { BadgeRuleFields } from '@/components/badge-rule-form';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowActions, RowHead, StatusPill } from '@/components/admin-table';
import { Card, Field, FormStatus, Submit, TextArea } from '@/components/ui';
import { allowedTransitions, getWorkflowSettings, publishBlocker } from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { describeBadgeRule, listBadges, type BadgeRow } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * LES BADGES ET LEURS CONDITIONS.
 *
 * Un badge publié sans règle serait une récompense inatteignable : la garde de
 * publication le refuse, et l'écran dit pourquoi avant le clic.
 *
 * Une table, et UN formulaire ouvert par `?modifier=<code>` ou `?nouveau=1`
 * (phase F). Un formulaire par badge empilait les mêmes identifiants de champs
 * autant de fois qu'il y avait de badges — y compris ceux de la RÈGLE, qui
 * sont les plus nombreux.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/badges';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminBadgesPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string; nouveau?: string }>;
}) {
  const { e, ok, modifier, nouveau } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [badges, subjects, settings] = await Promise.all([
    listBadges(client),
    getActiveSubjects(client, locale),
    getWorkflowSettings(client),
  ]);

  const blockers = await Promise.all(
    badges.map((badge) => publishBlocker(client, 'badge', badge.code)),
  );
  const blockerOf = new Map(badges.map((badge, index) => [badge.code, blockers[index] ?? null]));

  const subjectOptions = subjects.map((subject) => ({
    value: subject.code,
    label: subject.label,
  }));
  const subjectLabel = (code: string): string =>
    subjects.find((subject) => subject.code === code)?.label ?? code;

  const editing: BadgeRow | null = modifier
    ? (badges.find((badge) => badge.code === modifier) ?? null)
    : null;
  const creating = nouveau === '1';

  const columns = [
    { label: t('admin.badge.label') },
    { label: t('admin.table.rule') },
    { label: t('admin.table.order'), numeric: true },
    { label: t('admin.table.status') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="badges"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.badges.title')}</h1>
          <p className="ol-prose">{t('admin.badges.intro')}</p>
        </div>
        <Link className="ol-button ol-button--primary" href={`${PAGE}?nouveau=1`}>
          {t('admin.badges.new')}
        </Link>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <DataTable caption={t('admin.table.rows', { count: badges.length })} columns={columns}>
        {badges.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.badges.intro')}</EmptyRow>
        ) : (
          badges.map((badge) => (
            <tr key={badge.code}>
              <RowHead hint={badge.code}>{lineFor(badge.label, 'fr')}</RowHead>
              <td>{describeBadgeRule(badge.rule, t, subjectLabel)}</td>
              <td className="ol-table__num">{badge.sortOrder}</td>
              <td>
                <StatusPill status={badge.status} t={t} />
              </td>
              <td>
                <RowActions>
                  <Link href={`${PAGE}?modifier=${encodeURIComponent(badge.code)}`}>
                    {t('admin.action.edit')}
                  </Link>
                  <StatusActions
                    blocker={blockerOf.get(badge.code) ?? null}
                    entity="badge"
                    id={badge.code}
                    next={PAGE}
                    status={badge.status}
                    t={t}
                    transitions={allowedTransitions(badge.status, role, settings)}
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
          <p className="ol-hint">{editing.code}</p>
          <PublishState blocker={blockerOf.get(editing.code) ?? null} t={t} />

          <form action={updateBadgeAction} className="ol-stack ol-stack--tight">
            <input name="code" type="hidden" value={editing.code} />
            <Field
              defaultValue={lineFor(editing.label, 'fr')}
              label={t('admin.badge.label')}
              name="label"
            />
            <TextArea
              defaultValue={lineFor(editing.description, 'fr')}
              label={t('admin.badge.description')}
              name="description"
              rows={2}
            />
            <Field
              defaultValue={editing.iconName}
              hint={t('admin.badge.icon.hint')}
              label={t('admin.badge.icon')}
              name="icon_name"
            />
            <Field
              defaultValue={String(editing.sortOrder)}
              inputMode="numeric"
              label={t('admin.theme.order')}
              name="sort_order"
            />
            <BadgeRuleFields rule={editing.rule} subjects={subjectOptions} t={t} />
            <Submit label={t('common.save')} />
          </form>

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}

      {creating ? (
        <Card>
          <h2>{t('admin.badges.new')}</h2>
          <form action={createBadgeAction} className="ol-stack ol-stack--tight">
            <Field autoComplete="off" label={t('admin.badge.code')} name="code" />
            <Field label={t('admin.badge.label')} name="label" />
            <TextArea label={t('admin.badge.description')} name="description" rows={2} />
            <Field
              hint={t('admin.badge.icon.hint')}
              label={t('admin.badge.icon')}
              name="icon_name"
            />
            <Field
              defaultValue="0"
              inputMode="numeric"
              label={t('admin.theme.order')}
              name="sort_order"
            />
            <BadgeRuleFields rule={null} subjects={subjectOptions} t={t} />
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
