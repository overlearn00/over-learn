import Link from 'next/link';
import { notFound } from 'next/navigation';
import { formatDateTime, formatNumber } from '@over-learn/i18n';
import { Avatar } from '@/components/avatar';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getTestChildView } from '@/lib/simulation';
import { requireStaff } from '@/lib/staff';

/**
 * VOIR COMME CET ENFANT — EN LECTURE SEULE.
 *
 * CE QUE CET ÉCRAN N'EST PAS : une usurpation de session. On ne devient pas
 * l'enfant, on ne répond pas à sa place, et aucune action d'enfant n'est
 * atteignable depuis ici. La page affiche un instantané rendu par
 * `test_child_view`, qui est déclarée `stable` en base : elle ne PEUT pas
 * écrire, même si le code de cette page se trompait.
 *
 * POURQUOI PAS UNE VRAIE SESSION D'ENFANT : il faudrait fabriquer un jeton au
 * nom de quelqu'un d'autre. Le jour où ce mécanisme existe pour les comptes de
 * test, il existe aussi pour les comptes réels — et le `CLAUDE.md` est clair
 * sur le fait que personne ne lit le travail d'un enfant. Un instantané
 * limité aux familles de test ne crée pas cette porte.
 *
 * LES DATES SONT CELLES DU COMPTE. Si la famille est avancée de sept jours,
 * l'heure affichée ici est celle que la base applique à cette famille, pas
 * celle de l'horloge du serveur.
 */
export const dynamic = 'force-dynamic';

export default async function AdminSimulationChildPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;

  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  const view = await getTestChildView(client, id);
  if (!view) notFound();

  // Les formes viennent de la base, comme pour l'enfant : une carte de formes
  // écrite ici divergerait le jour où une pièce est ajoutée.
  const { data: items } = await client.from('avatar_items').select('key, shape_key');
  const shapes = Object.fromEntries((items ?? []).map((item) => [item.key, item.shape_key]));

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="simulation"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.simulation.child.title', { name: view.firstName })}</h1>
      <p className="ol-alert ol-alert--info">{t('admin.simulation.child.readOnly')}</p>

      <Card>
        <dl className="ol-stack ol-stack--tight">
          <dt>{t('admin.simulation.simulatedNow')}</dt>
          <dd>{formatDateTime(view.simulatedNow, locale)}</dd>
          <dt>{t('admin.simulation.child.answered')}</dt>
          <dd>{formatNumber(view.answered, locale)}</dd>
          <dt>{t('admin.simulation.child.correct')}</dt>
          <dd>{formatNumber(view.correct, locale)}</dd>
          <dt>{t('admin.simulation.child.days')}</dt>
          <dd>{formatNumber(view.distinctDays, locale)}</dd>
        </dl>
      </Card>

      <Card>
        <h2>{t('admin.simulation.child.avatar')}</h2>
        {/*
          Le même composant que celui de l'enfant : un aperçu redessiné pour
          l'administration finirait par montrer autre chose que ce que l'enfant
          voit, et c'est précisément ce qu'on vient vérifier.
        */}
        <Avatar choice={view.avatar} shapes={shapes} />
      </Card>

      <Card>
        <h2>{t('admin.simulation.child.badges')}</h2>
        {view.badges.length === 0 ? (
          <p className="ol-muted">{t('admin.simulation.child.noBadge')}</p>
        ) : (
          <ul>
            {view.badges.map((badge) => (
              <li key={badge.code}>
                <span>{badge.code}</span>
                <span className="ol-hint">{formatDateTime(badge.awardedAt, locale)}</span>
              </li>
            ))}
          </ul>
        )}
      </Card>

      <nav className="ol-row">
        <Link href="/admin/simulation">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
