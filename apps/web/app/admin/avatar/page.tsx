import { StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus } from '@/components/ui';
import { allowedTransitions, getWorkflowSettings } from '@/lib/admin';
import { getPage } from '@/lib/i18n';
import { listAvatarItems, listBadges } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Les pièces d'avatar.
 *
 * En lecture et en publication seulement. Ajouter une pièce demande une
 * FORME — la clé `shape_key` que le composant SVG sait dessiner — donc du
 * code : offrir un champ libre laisserait créer une pièce qui ne s'affiche
 * pas. Ce qui se règle ici est ce qui se règle sans code : le nom montré à
 * l'enfant, l'ordre, le badge qui débloque, et la publication.
 */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminAvatarPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [items, badges, settings] = await Promise.all([
    listAvatarItems(client),
    listBadges(client),
    getWorkflowSettings(client),
  ]);

  const badgeLabel = new Map(badges.map((badge) => [badge.code, lineFor(badge.label, 'fr')]));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="avatar"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.avatar.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">{t('admin.avatar.intro')}</p>

      {items.length === 0 ? <p className="ol-muted">{t('admin.avatar.empty')}</p> : null}

      {items.map((item) => (
        <Card key={item.key}>
          <h2>{lineFor(item.label, 'fr')}</h2>
          <p className="ol-hint">{item.key}</p>
          <p className="ol-muted">{t(`admin.avatar.category.${item.category}`)}</p>
          <p className="ol-hint">{item.shapeKey}</p>
          <p className="ol-muted">
            {item.unlockBadgeCode
              ? (badgeLabel.get(item.unlockBadgeCode) ?? item.unlockBadgeCode)
              : t('admin.avatar.unlock.none')}
          </p>
          <StatusTag status={item.status} t={t} />

          <StatusActions
            entity="avatar_item"
            id={item.key}
            next="/admin/avatar"
            status={item.status}
            t={t}
            transitions={allowedTransitions(item.status, role, settings)}
          />
        </Card>
      ))}
    </AdminShell>
  );
}
