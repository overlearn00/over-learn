import Link from 'next/link';
import { AdminShell } from '@/components/admin-shell';
import { DataTable, EmptyRow, Pill, RowActions, RowHead } from '@/components/admin-table';
import { Card, Checkbox, FormStatus, Submit } from '@/components/ui';
import { updateLevelAction } from '@/app/admin/niveaux/actions';
import { getPage } from '@/lib/i18n';
import { getAdminLevels, type AdminLevel } from '@/lib/levels';
import { requireStaff } from '@/lib/staff';
import type { Translator } from '@over-learn/i18n';

/**
 * LES NIVEAUX SCOLAIRES : lesquels on annonce.
 *
 * POURQUOI CET ÉCRAN EXISTE. Les douze niveaux sont ouverts depuis le premier
 * jour et seule la Quatrième a du contenu publié. Un relecteur d'Apple qui
 * crée un enfant en CP voit une application vide — motif de rejet 2.1, le plus
 * courant pour une première soumission. Le garde-fou est de n'annoncer que les
 * niveaux servis, et il ne demande ni migration ni déploiement :
 * `school_levels.is_active` est une donnée, et la RLS ne montre aux familles
 * que les niveaux actifs. Il manquait seulement la case à cocher.
 *
 * CE QUE CET ÉCRAN NE FAIT PAS : décider. Quels niveaux annoncer est une
 * décision d'Ibrahima et d'Aïda ; ce fichier livre l'outil pour la prendre, et
 * surtout pour la prendre en SACHANT. D'où les deux colonnes qui pèsent plus
 * que l'interrupteur :
 *
 *   * CONTENU PUBLIÉ, compté par `content_coverage()` en base — la même
 *     fonction que le tableau de bord. Fermer un niveau qui a du contenu reste
 *     possible ; ce qui n'est pas possible, c'est de le faire sans le voir.
 *   * ENFANTS INSCRITS, compté par `children_count_by_level()`. Un nombre,
 *     jamais un prénom : un écran d'équipe n'a pas à nommer les enfants pour
 *     dire combien ils sont.
 *
 * Même forme que l'écran des matières : une table pour voir les douze
 * ENSEMBLE, et un formulaire ouvert par `?modifier=<code>`. On vient ici pour
 * comparer des lignes, pas pour lire douze cartes empilées.
 */
export const dynamic = 'force-dynamic';

const PAGE = '/admin/niveaux';

/** Ce que la couverture dit d'un niveau, mots d'abord, couleur ensuite. */
function CoverageCell({ level, t }: { level: AdminLevel; t: Translator }) {
  const published = level.publishedExercises + level.publishedResources;

  return (
    <span className="ol-matrix__cell">
      {published === 0 ? (
        <span className="ol-matrix__gap">{t('admin.home.coverage.none')}</span>
      ) : (
        <>
          <span>{t('admin.home.coverage.exercises', { count: level.publishedExercises })}</span>
          <span>{t('admin.home.coverage.resources', { count: level.publishedResources })}</span>
        </>
      )}
      {level.waiting > 0 ? (
        <span className="ol-hint">
          {t('admin.home.coverage.waiting', { count: level.waiting })}
        </span>
      ) : null}
    </span>
  );
}

export default async function AdminLevelsPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; modifier?: string }>;
}) {
  const { e, ok, modifier } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const { levels, coverageUnavailable, childrenUnavailable } = await getAdminLevels(client, locale);
  const editing = modifier ? (levels.find((level) => level.code === modifier) ?? null) : null;

  const columns = [
    { label: t('common.level') },
    { label: t('admin.level.cycle') },
    { label: t('admin.level.coverage') },
    { label: t('admin.level.children') },
    { label: t('admin.table.status') },
    { label: t('admin.table.actions') },
  ];

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="levels"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <header className="ol-page-head">
        <div>
          <h1>{t('admin.levels.title')}</h1>
          <p className="ol-prose">{t('admin.levels.intro')}</p>
        </div>
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <DataTable caption={t('admin.table.rows', { count: levels.length })} columns={columns}>
        {levels.length === 0 ? (
          <EmptyRow columns={columns.length}>{t('admin.levels.intro')}</EmptyRow>
        ) : (
          levels.map((level) => {
            const published = level.publishedExercises + level.publishedResources;
            return (
              <tr key={level.code}>
                <RowHead hint={level.code}>{level.label}</RowHead>
                <td>{t(`admin.cycle.${level.cycle}`)}</td>
                <td>
                  {coverageUnavailable ? (
                    t('admin.home.kpi.unavailable')
                  ) : (
                    <CoverageCell level={level} t={t} />
                  )}
                </td>
                <td className="ol-table__num">
                  {level.children === null
                    ? t('admin.home.kpi.unavailable')
                    : t('admin.level.children.count', { count: level.children })}
                </td>
                <td>
                  <span className="ol-matrix__cell">
                    {level.isActive ? (
                      <Pill tone="ok">{t('admin.level.open')}</Pill>
                    ) : (
                      <Pill tone="off">{t('admin.table.inactive')}</Pill>
                    )}
                    {/* Un niveau fermé QUI A DU CONTENU : le dire, et ne pas
                        l'empêcher. C'est un état légitime — on prépare un
                        niveau avant de l'ouvrir — mais c'est aussi la seule
                        façon de publier pour personne sans s'en apercevoir. */}
                    {!level.isActive && !coverageUnavailable && published > 0 ? (
                      <span className="ol-hint">{t('admin.level.closed.warning')}</span>
                    ) : null}
                  </span>
                </td>
                <td>
                  <RowActions>
                    <Link href={`${PAGE}?modifier=${encodeURIComponent(level.code)}`}>
                      {t('admin.action.edit')}
                    </Link>
                  </RowActions>
                </td>
              </tr>
            );
          })
        )}
      </DataTable>

      {editing ? (
        <Card>
          <h2>{editing.label}</h2>
          <p className="ol-hint">{editing.code}</p>

          {/* CE QU'ON FERME, RAPPELÉ DANS LE FORMULAIRE. La table le dit déjà,
              mais c'est ici qu'on clique, et la ligne est peut-être à dix
              lignes au-dessus. */}
          <p className="ol-prose">
            {childrenUnavailable || editing.children === null
              ? t('admin.home.kpi.unavailable')
              : t('admin.level.children.count', { count: editing.children })}
          </p>

          <form action={updateLevelAction} className="ol-stack ol-stack--tight">
            <input name="code" type="hidden" value={editing.code} />
            <Checkbox
              defaultChecked={editing.isActive}
              label={t('admin.level.active')}
              name="is_active"
            />
            <p className="ol-hint" id="level-active-hint">
              {t('admin.level.active.hint')}
            </p>
            <Submit describedBy="level-active-hint" label={t('common.save')} variant="primary" />
          </form>

          <nav className="ol-row">
            <Link href={PAGE}>{t('common.back')}</Link>
          </nav>
        </Card>
      ) : null}
    </AdminShell>
  );
}
