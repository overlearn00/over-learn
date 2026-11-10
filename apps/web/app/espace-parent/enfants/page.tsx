import Link from 'next/link';
import { EmptyState } from '@/components/empty-state';
import { ParentShell } from '@/components/parent-shell';
import { Card, FormStatus } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listChildren, requireUnlockedParent } from '@/lib/session';

/** Liste des profils enfants. Le compteur rappelle la limite du compte. */
export const dynamic = 'force-dynamic';

export default async function ChildrenPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, userId, state } = await requireUnlockedParent('/espace-parent/enfants');
  const { locale, t } = await getPage(client, state.locale);

  const children = await listChildren(client, userId, locale);

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="children"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('children.title')}</h1>
      <p className="ol-prose">{t('children.intro')}</p>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-muted">
        {t('children.count', { count: state.children_count, max: state.max_children })}
      </p>

      {/* État vide illustré (phase E) : il dit ce qui manque, et l'action est
          juste en dessous — le bouton d'ajout de cet écran. */}
      {children.length === 0 ? (
        <EmptyState
          body={t('children.empty')}
          kind="children"
          title={t('parent.overview.noChildren.title')}
        />
      ) : null}

      <ul className="ol-list">
        {children.map((child) => (
          <li key={child.id}>
            <Card>
              <h2>{child.first_name}</h2>
              <p className="ol-muted">{t('child.home.level', { level: child.level_label })}</p>
              <div className="ol-row">
                <Link href={`/espace-parent/enfants/${child.id}`}>{t('common.edit')}</Link>
                <Link href={`/espace-parent/enfants/${child.id}/progres`}>{t('progress.see')}</Link>
              </div>
            </Card>
          </li>
        ))}
      </ul>

      <nav className="ol-row">
        {/* Le bouton disparaît à la limite : la base refuserait de toute façon
            (OL002), mais proposer un geste impossible est une mauvaise manière. */}
        {state.can_add_child ? (
          <Link className="ol-button ol-button--primary" href="/espace-parent/enfants/nouveau">
            {t('children.add')}
          </Link>
        ) : (
          <p className="ol-alert ol-alert--info">{t('error.OL002')}</p>
        )}
        <Link href="/espace-parent">{t('common.back')}</Link>
      </nav>
    </ParentShell>
  );
}
