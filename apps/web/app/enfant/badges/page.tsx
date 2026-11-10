import { redirect } from 'next/navigation';
import { BadgeIcon } from '@/components/badge-icon';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listChildBadges } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';

/**
 * LA GALERIE DE BADGES.
 *
 * Gagnés ET à gagner, avec la condition écrite en clair. Un badge dont on
 * ignore la règle n'est pas un objectif, c'est une surprise — et une surprise
 * ne fait travailler personne.
 *
 * CE QUE LA REVUE DE LA PHASE D A CHANGÉ : chaque badge a maintenant une image,
 * et les deux états se distinguent au premier regard.
 *
 * Avant, c'était une liste de cartes grises identiques, le mot « Gagné » ou
 * « À gagner » en petit sous le titre. Un badge est une récompense : sans
 * image, il n'y a rien à vouloir, et un enfant de huit ans ne parcourt pas une
 * liste pour comparer deux mots.
 *
 * L'ÉTAT N'EST JAMAIS PORTÉ PAR LA SEULE COULEUR : la vignette gagnée est
 * pleine, l'objectif est au contour et son icône est atténuée, et le mot est
 * écrit dans les deux cas. C'est la règle de la charte pour les élèves
 * daltoniens, et c'est aussi ce qui le rend lisible par un lecteur d'écran.
 *
 * Les gagnés d'abord : l'ordre vient de `listChildBadges`, partagé avec
 * l'accueil, pour que le même badge ne soit pas à deux places selon l'écran.
 */
export const dynamic = 'force-dynamic';

export default async function BadgesPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/badges'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const badges = await listChildBadges(client, locale, child.id);
  const earnedCount = badges.filter((badge) => badge.earned).length;

  return (
    <ChildShell t={t} tab="home" wide>
      <h1 className="ol-screen-title">{t('badges.title')}</h1>

      {badges.length === 0 ? (
        <Card>
          <p className="ol-muted">{t('badges.empty')}</p>
        </Card>
      ) : (
        <>
          {/* Le compte est dit en mots, et positivement : « 1 badge sur 5 »
              plutôt qu'un pourcentage. Un enfant qui lit « 20 % » n'apprend
              rien sur ce qu'il peut faire ensuite. */}
          <p className="ol-card-meta">
            {t('badges.count', { earned: String(earnedCount), total: String(badges.length) })}
          </p>

          <ul className="ol-badge-grid">
            {badges.map((badge) => (
              <li key={badge.code}>
                <article
                  className={`ol-badge-card ${
                    badge.earned ? 'ol-badge-card--earned' : 'ol-badge-card--locked'
                  }`}
                >
                  <span className="ol-badge-card__medal">
                    <BadgeIcon name={badge.iconName} />
                  </span>
                  <h2 className="ol-badge-card__title">{badge.label}</h2>
                  <p className="ol-badge-card__state">
                    {badge.earned ? t('badges.earned') : t('badges.to.earn')}
                  </p>
                  <p className="ol-prose">{badge.description}</p>
                </article>
              </li>
            ))}
          </ul>
        </>
      )}
    </ChildShell>
  );
}
