import Link from 'next/link';
import { PublishState, StatusActions } from '@/components/admin-nav';
import { BadgeForm } from '@/components/badge-form';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, RowActions, RowHead, StatusPill } from '@/components/admin-table';
import { Card, FormStatus } from '@/components/ui';
import { allowedTransitions, getWorkflowSettings, publishBlocker } from '@/lib/admin';
import { badgeFormLabels } from '@/lib/admin-labels';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { describeBadgeRule, listBadges, type BadgeRow } from '@/lib/pilotage';
import { getStaffSubjects, subjectChoices } from '@/lib/reference';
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
    getStaffSubjects(client, locale),
    getWorkflowSettings(client),
  ]);

  const blockers = await Promise.all(
    badges.map((badge) => publishBlocker(client, 'badge', badge.code)),
  );
  const blockerOf = new Map(badges.map((badge, index) => [badge.code, blockers[index] ?? null]));

  // Fermées comprises : la condition d'un badge peut porter sur une matière
  // fermée depuis, et son code n'apprend rien à personne.
  const subjectLabel = (code: string): string =>
    subjects.find((subject) => subject.value === code)?.label ?? code;

  const editing: BadgeRow | null = modifier
    ? (badges.find((badge) => badge.code === modifier) ?? null)
    : null;
  const creating = !editing && nouveau === '1';
  const ruleSubject = String(
    (editing?.rule as { subject_code?: unknown } | null | undefined)?.subject_code ?? '',
  );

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

      {/* Formulaire ouvert, c'est LUI qui porte la seule zone `aria-live`. */}
      {editing || creating ? null : <FormStatus errorKey={e} successKey={ok} t={t} />}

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

          <BadgeForm
            key={editing.code}
            labels={badgeFormLabels(t)}
            notice={noticeFrom(t, e, ok)}
            stored={{
              code: editing.code,
              label: lineFor(editing.label, 'fr'),
              description: lineFor(editing.description, 'fr'),
              iconName: editing.iconName,
              sortOrder: editing.sortOrder,
              rule: editing.rule,
            }}
            subjects={subjectChoices(subjects, ruleSubject)}
          />

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}

      {creating ? (
        <Card>
          <h2>{t('admin.badges.new')}</h2>
          <BadgeForm
            labels={badgeFormLabels(t)}
            notice={noticeFrom(t, e, ok)}
            subjects={subjectChoices(subjects, '')}
          />

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
