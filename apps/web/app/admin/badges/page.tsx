import { createBadgeAction, updateBadgeAction } from '@/app/admin/badges/actions';
import { PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { BadgeRuleFields } from '@/components/badge-rule-form';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, Submit, TextArea } from '@/components/ui';
import { allowedTransitions, getWorkflowSettings, publishBlocker } from '@/lib/admin';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { describeBadgeRule, listBadges } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Les badges et leurs conditions.
 *
 * Un badge publié sans règle serait une récompense inatteignable : la garde de
 * publication le refuse, et l'écran dit pourquoi avant le clic.
 */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminBadgesPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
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

  const subjectOptions = subjects.map((subject) => ({
    value: subject.code,
    label: subject.label,
  }));
  const subjectLabel = (code: string): string =>
    subjects.find((subject) => subject.code === code)?.label ?? code;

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
      <h1>{t('admin.badges.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.badges.intro')}</p>

      {badges.map((badge, index) => (
        <Card key={badge.code}>
          <h2>{lineFor(badge.label, 'fr')}</h2>
          <p className="ol-hint">{badge.code}</p>
          <StatusTag status={badge.status} t={t} />
          <p className="ol-muted">
            {t('admin.badge.rule.current', {
              rule: describeBadgeRule(badge.rule, t, subjectLabel),
            })}
          </p>
          <PublishState blocker={blockers[index] ?? null} t={t} />

          <form action={updateBadgeAction} className="ol-stack ol-stack--tight">
            <input name="code" type="hidden" value={badge.code} />
            <Field
              defaultValue={lineFor(badge.label, 'fr')}
              label={t('admin.badge.label')}
              name="label"
            />
            <TextArea
              defaultValue={lineFor(badge.description, 'fr')}
              label={t('admin.badge.description')}
              name="description"
              rows={2}
            />
            <Field
              defaultValue={badge.iconName}
              hint={t('admin.badge.icon.hint')}
              label={t('admin.badge.icon')}
              name="icon_name"
            />
            <Field
              defaultValue={String(badge.sortOrder)}
              inputMode="numeric"
              label={t('admin.theme.order')}
              name="sort_order"
            />
            <BadgeRuleFields rule={badge.rule} subjects={subjectOptions} t={t} />
            <Submit label={t('common.save')} />
          </form>

          <StatusActions
            entity="badge"
            id={badge.code}
            next="/admin/badges"
            status={badge.status}
            t={t}
            transitions={allowedTransitions(badge.status, role, settings)}
          />
        </Card>
      ))}

      <Card>
        <h2>{t('admin.badges.new')}</h2>
        <form action={createBadgeAction} className="ol-stack ol-stack--tight">
          <Field autoComplete="off" label={t('admin.badge.code')} name="code" />
          <Field label={t('admin.badge.label')} name="label" />
          <TextArea label={t('admin.badge.description')} name="description" rows={2} />
          <Field hint={t('admin.badge.icon.hint')} label={t('admin.badge.icon')} name="icon_name" />
          <Field
            defaultValue="0"
            inputMode="numeric"
            label={t('admin.theme.order')}
            name="sort_order"
          />
          <BadgeRuleFields rule={null} subjects={subjectOptions} t={t} />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>
    </AdminShell>
  );
}
