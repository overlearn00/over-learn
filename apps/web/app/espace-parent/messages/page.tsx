import Link from 'next/link';
import { EmptyState } from '@/components/empty-state';
import {
  markNotificationsReadAction,
  setNotificationPrefsAction,
} from '@/app/espace-parent/messages/actions';
import { ParentShell } from '@/components/parent-shell';
import { Card, Checkbox, FormStatus, Submit } from '@/components/ui';
import { formatDateTime } from '@over-learn/i18n';
import { getPage } from '@/lib/i18n';
import { listChildren, requireUnlockedParent } from '@/lib/session';

/**
 * LES MESSAGES DU PARENT.
 *
 * Dans l'application, jamais poussés sur un téléphone. Les garde-fous — heures
 * calmes, plafond hebdomadaire — sont affichés : un parent qui ne reçoit rien
 * un soir doit comprendre que c'est voulu, pas que ça ne marche pas.
 */
export const dynamic = 'force-dynamic';

export default async function MessagesPage({
  searchParams,
}: {
  searchParams: Promise<{ ok?: string; e?: string }>;
}) {
  const { client, userId, state } = await requireUnlockedParent('/espace-parent/messages');
  const { locale, t } = await getPage(client, state.locale);
  const { ok, e } = await searchParams;

  const { data: notifications } = await client
    .from('notifications')
    .select('id, kind, payload, created_at, read_at')
    .order('created_at', { ascending: false })
    .limit(50);

  const { data: parent } = await client
    .from('parents')
    .select('notification_prefs')
    .eq('id', userId)
    .maybeSingle();

  const { data: settings } = await client
    .from('app_settings')
    .select('key, value')
    .in('key', [
      'notifications_quiet_hours_start',
      'notifications_quiet_hours_end',
      'notifications_max_per_week',
    ]);

  const setting = (key: string, fallback: string): string => {
    const row = (settings ?? []).find((item) => item.key === key);
    return row ? String(row.value) : fallback;
  };

  const children = await listChildren(client, userId, locale);
  const childName = new Map(children.map((child) => [child.id, child.first_name]));
  const prefs = (parent?.notification_prefs ?? {}) as { in_app?: boolean };

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="notifications"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('notifications.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      {(notifications ?? []).length === 0 ? (
        <EmptyState
          body={t('notifications.empty')}
          kind="messages"
          title={t('notifications.empty.title')}
        />
      ) : (
        <>
          <ul className="ol-list">
            {(notifications ?? []).map((notification) => {
              const payload = (notification.payload ?? {}) as { child_id?: string };
              return (
                <li key={notification.id}>
                  <Card>
                    <p className="ol-prose">
                      {t(`notifications.${notification.kind}`, {
                        child: childName.get(payload.child_id ?? '') ?? '',
                      })}
                    </p>
                    <p className="ol-muted">{formatDateTime(notification.created_at, locale)}</p>
                  </Card>
                </li>
              );
            })}
          </ul>

          <form action={markNotificationsReadAction}>
            <Submit label={t('notifications.mark.read')} />
          </form>
        </>
      )}

      <Card>
        <form action={setNotificationPrefsAction} className="ol-stack ol-stack--tight">
          <Checkbox
            defaultChecked={prefs.in_app !== false}
            label={t('notifications.prefs')}
            name="in_app"
          />
          <Submit label={t('common.save')} />
        </form>
        <p className="ol-muted ol-prose">
          {t('notifications.quiet', {
            start: setting('notifications_quiet_hours_start', '21'),
            end: setting('notifications_quiet_hours_end', '8'),
            max: setting('notifications_max_per_week', '3'),
          })}
        </p>
      </Card>

      <nav className="ol-row">
        <Link className="ol-button" href="/espace-parent">
          {t('common.back')}
        </Link>
      </nav>
    </ParentShell>
  );
}
