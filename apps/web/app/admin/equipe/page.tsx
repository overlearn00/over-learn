import { formatDate } from '@over-learn/i18n';
import { inviteStaffAction, revokeStaffRoleAction } from '@/app/admin/equipe/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, SelectField, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listStaff } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * L'équipe.
 *
 * On invite par ADRESSE : le lien envoyé laisse la personne poser son mot de
 * passe, puis inscrire son second facteur. Une adresse déjà connue reçoit
 * simplement son rôle — il n'y a rien à lui envoyer.
 *
 * Les adresses affichées ici sont celles de COLLÈGUES, pas de clients, et la
 * fonction qui les rend vérifie elle-même le rôle de l'appelant.
 *
 * L'avertissement sur le dernier administrateur est affiché en permanence et
 * non seulement au moment du refus : découvrir la règle en se retirant
 * soi-même serait un mauvais moment pour l'apprendre.
 */
export const dynamic = 'force-dynamic';

const ROLES = ['admin', 'editor', 'support', 'tutor'] as const;

export default async function AdminTeamPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  const members = await listStaff(client);
  const admins = members.filter((member) => member.role === 'admin').length;

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="team"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.team.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.team.intro')}</p>
      <p className="ol-hint">{t('admin.team.roles.explained')}</p>

      {admins <= 1 ? <p className="ol-alert ol-alert--info">{t('admin.team.lastAdmin')}</p> : null}

      {members.length === 0 ? <p className="ol-muted">{t('admin.team.empty')}</p> : null}

      {members.map((member) => (
        <Card key={member.userId}>
          <h2>{member.email}</h2>
          <p className="ol-muted">{t(`admin.role.${member.role}`)}</p>
          <p className="ol-hint">
            {t('admin.team.since', { date: formatDate(new Date(member.since), locale) })}
          </p>

          <form action={revokeStaffRoleAction}>
            <input name="user_id" type="hidden" value={member.userId} />
            <Submit label={t('admin.team.revoke')} variant="danger" />
          </form>
        </Card>
      ))}

      <Card>
        <h2>{t('admin.team.invite')}</h2>
        <p className="ol-hint">{t('admin.team.invite.explained')}</p>
        <form action={inviteStaffAction} className="ol-stack ol-stack--tight">
          <Field
            autoComplete="off"
            hint={t('admin.team.email.hint')}
            label={t('admin.team.email')}
            name="email"
            type="email"
          />
          <SelectField
            label={t('admin.team.role')}
            name="role"
            options={ROLES.map((role) => ({ value: role, label: t(`admin.role.${role}`) }))}
          />
          <Submit label={t('admin.team.invite')} variant="primary" />
        </form>
      </Card>
    </AdminShell>
  );
}
