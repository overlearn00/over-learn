import Link from 'next/link';
import { ParentShell } from '@/components/parent-shell';
import { Card, FormStatus } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listChildren, requireUnlockedParent } from '@/lib/session';

/**
 * ESPACE PARENT — vue d'ensemble, derrière le code.
 *
 * La progression n'existe pas encore (phase 2) : plutôt que de montrer des
 * graphiques vides ou des zéros, on dit ce qui arrive. Un état vide qui
 * explique vaut mieux qu'un tableau de bord qui mentirait par omission.
 */
export const dynamic = 'force-dynamic';

export default async function ParentAreaPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state } = await requireUnlockedParent('/espace-parent');
  const { locale, t } = await getPage(client, state.locale);

  const children = await listChildren(client, locale);

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="overview"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('parent.area.title')}</h1>
      <p className="ol-prose">{t('parent.area.intro')}</p>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <nav className="ol-row">
        <Link className="ol-button" href="/espace-parent/enfants">
          {t('nav.children')}
        </Link>
        <Link className="ol-button" href="/espace-parent/messages">
          {t('notifications.title')}
        </Link>
        <Link className="ol-button" href="/espace-parent/abonnement">
          {t('billing.menu')}
        </Link>
        <Link className="ol-button" href="/espace-parent/reglages">
          {t('nav.settings')}
        </Link>
        <Link className="ol-button ol-button--primary" href="/qui-joue">
          {t('nav.childMode')}
        </Link>
      </nav>

      {/* L'administration n'apparaît que pour l'équipe. Ce n'est pas une
          protection — `/admin` vérifie le rôle, et la RLS ne rendrait aucun
          brouillon à un parent — seulement l'absence d'un lien inutile. */}
      {state.staff_role ? (
        <nav className="ol-row">
          <Link className="ol-button" href="/admin">
            {t('admin.menu')}
          </Link>
        </nav>
      ) : null}

      {children.length === 0 ? (
        <p className="ol-alert ol-alert--info">{t('parent.overview.noChildren')}</p>
      ) : (
        <div className="ol-grid">
          {children.map((child) => (
            <Card key={child.id}>
              <h2>{child.first_name}</h2>
              <p className="ol-muted">{t('child.home.level', { level: child.level_label })}</p>
              <Link href={`/espace-parent/enfants/${child.id}/progres`}>{t('progress.see')}</Link>
            </Card>
          ))}
        </div>
      )}
    </ParentShell>
  );
}
