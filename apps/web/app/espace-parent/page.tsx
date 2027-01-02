import type { Metadata } from 'next';
import Link from 'next/link';
import { Avatar } from '@/components/avatar';
import { BadgeIcon } from '@/components/badge-icon';
import { EmptyState } from '@/components/empty-state';
import { FamilyTimezone } from '@/components/family-timezone';
import { ParentShell } from '@/components/parent-shell';
import { ProgressRing } from '@/components/progress-ring';
import { FormStatus } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { subjectTone } from '@/lib/subject-tone';
import { getPage } from '@/lib/i18n';
import { getChildMetrics, getChildStreak, getLastActivity, listChildBadges } from '@/lib/resources';
import { listChildren, requireUnlockedParent } from '@/lib/session';
import { pageMetadata } from '@/lib/metadata';
import { formatDate } from '@over-learn/i18n';

/**
 * ESPACE PARENT — le tableau de bord, derrière le code.
 *
 * UNE CARTE PAR ENFANT (phase E du plan design v2). Ce qu'un parent vient
 * chercher, dans cet ordre : est-ce que mon enfant travaille (dernière
 * activité, série en cours), est-ce que ça avance (une matière, un anneau), et
 * qu'est-ce qu'il a gagné (les derniers badges). Le détail est à un clic, sur
 * la page de progression.
 *
 * TOUT CE QUI EST CHIFFRÉ VIENT DE LA BASE : `child_metrics` pour les
 * matières (la même fonction que l'écran de l'élève — le parent et l'enfant
 * lisent le même nombre), `child_streak` pour la série, les badges et la date
 * par des lectures soumises à la RLS. Cette page choisit une mise en page, et
 * rien d'autre.
 *
 * Ce qui n'y est PAS : le détail des réponses. La RLS le ferme tant que
 * `attempts_parent_visibility` vaut « aggregate », et c'est voulu — un enfant
 * qui se sait relu réponse par réponse n'ose plus se tromper.
 */
export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('nav.parentArea');
}

export default async function ParentAreaPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state } = await requireUnlockedParent('/espace-parent');
  const { locale, t } = await getPage(client, state.locale);

  const [children, subjects] = await Promise.all([
    listChildren(client, locale),
    getActiveSubjects(client, locale),
  ]);

  // Une lecture par enfant et par source, en parallèle : une famille a peu
  // d'enfants, et chaque source est déjà une fonction en base.
  //
  // L'AVATAR N'EN FAIT PLUS PARTIE (lot J) : `children_for_device` le rend avec
  // le profil, choix et table des formes compris. Cette page appelait
  // `getAvatarState` par enfant, qui lit le catalogue entier d'`avatar_items`
  // ET le message du jour — un message que la carte du parent n'affiche pas.
  // Trois lectures par enfant pour une image, remplacées par zéro.
  const overviews = await Promise.all(
    children.map(async (child) => {
      const [metrics, streak, badges, lastActivity] = await Promise.all([
        getChildMetrics(client, child.id),
        getChildStreak(client, child.id),
        listChildBadges(client, locale, child.id),
        getLastActivity(client, child.id),
      ]);
      return {
        child,
        metrics,
        streak,
        lastActivity,
        recentBadges: badges.filter((badge) => badge.earned).slice(0, 3),
      };
    }),
  );

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="overview"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <FamilyTimezone known={state.timezone} />
      <header className="ol-page-head">
        <div>
          <h1>{t('parent.area.title')}</h1>
          <p className="ol-prose">{t('parent.area.intro')}</p>
        </div>
        {/* L'action de l'écran : passer en mode enfant. Les destinations de
            l'espace parent sont dans la coquille, pas répétées ici. */}
        {children.length > 0 ? (
          <Link className="ol-button ol-button--primary" href="/qui-joue">
            {t('nav.childMode')}
          </Link>
        ) : null}
      </header>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      {children.length === 0 ? (
        <EmptyState
          action={
            <Link className="ol-button ol-button--primary" href="/espace-parent/enfants/nouveau">
              {t('parent.overview.addChild')}
            </Link>
          }
          body={t('parent.overview.noChildren')}
          kind="children"
          title={t('parent.overview.noChildren.title')}
        />
      ) : (
        <ul className="ol-child-cards">
          {overviews.map(({ child, metrics, streak, lastActivity, recentBadges }) => (
            <li key={child.id}>
              <article className="ol-child-card">
                <header className="ol-child-card__head">
                  {/* Le couple vient de `children_for_device` : `choice` est le
                      choix de l'enfant, `shapes` la table des formes des
                      pièces publiées qu'il porte. Sans avatar, les deux sont
                      vides et le composant dessine son défaut. */}
                  <Avatar
                    choice={child.avatar ?? {}}
                    shapes={child.avatar_shapes ?? {}}
                    size="small"
                  />
                  <div>
                    <h2 className="ol-card-title">{child.first_name}</h2>
                    <p className="ol-card-meta">
                      {t('child.home.level', { level: child.level_label })}
                    </p>
                  </div>
                </header>

                {/* Est-ce que mon enfant travaille ? La date de la dernière
                    série, et la série en cours quand il y en a une. */}
                <p className="ol-card-meta">
                  {lastActivity
                    ? t('parent.overview.lastActivity', {
                        date: formatDate(lastActivity, locale, { dateStyle: 'medium' }),
                      })
                    : t('parent.overview.noActivity')}
                </p>
                {streak > 0 ? (
                  <p className="ol-streak">{t('child.home.streak', { days: streak })}</p>
                ) : null}

                {/* Est-ce que ça avance ? Un anneau par matière, et la phrase
                    dessous : l'anneau ne porte jamais l'information seul. */}
                <div className="ol-ring-row">
                  {subjects.map((subject, index) => {
                    const row = metrics.bySubject[subject.code];
                    return (
                      <ProgressRing
                        caption={
                          row
                            ? t('progress.ratio', { correct: row.solved, total: row.attempted })
                            : t('parent.overview.subject.none')
                        }
                        key={subject.code}
                        label={subject.shortLabel}
                        tone={subjectTone(index)}
                        total={row?.attempted ?? 0}
                        value={row?.solved ?? 0}
                      />
                    );
                  })}
                </div>

                {/* Qu'est-ce qu'il a gagné ? Les trois derniers badges. */}
                {recentBadges.length > 0 ? (
                  <div className="ol-stack ol-stack--tight">
                    <h3 className="ol-section-label">{t('parent.overview.badges')}</h3>
                    <ul className="ol-badge-row">
                      {recentBadges.map((badge) => (
                        <li className="ol-badge-chip ol-badge-chip--earned" key={badge.code}>
                          <BadgeIcon name={badge.iconName} />
                          <span className="ol-badge-chip__name">{badge.label}</span>
                        </li>
                      ))}
                    </ul>
                  </div>
                ) : null}

                <Link className="ol-link" href={`/espace-parent/enfants/${child.id}/progres`}>
                  {t('progress.see')}
                </Link>
              </article>
            </li>
          ))}
        </ul>
      )}
    </ParentShell>
  );
}
