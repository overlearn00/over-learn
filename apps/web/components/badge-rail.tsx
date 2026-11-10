import Link from 'next/link';
import { BadgeIcon } from '@/components/badge-icon';
import type { ChildBadge } from '@/lib/resources';

/**
 * LA CARTE DES BADGES, SUR L'ACCUEIL.
 *
 * Défaut relevé à la revue de la phase D : la carte annonçait « À gagner »
 * alors que « Premier pas » venait d'être gagné. Elle disait donc exactement
 * l'inverse de ce qui s'était passé, au moment où l'enfant venait le chercher.
 *
 * Maintenant : les badges GAGNÉS en premier, avec leur icône, puis les
 * objectifs, grisés. L'état n'est jamais porté par la seule couleur — chaque
 * pastille porte le mot (« Gagné », « À gagner ») pour le lecteur d'écran, et
 * la pastille gagnée est pleine là où l'objectif est au contour.
 *
 * Trois pastilles au plus : c'est une carte d'accueil, pas la galerie. Le lien
 * vers la galerie est toujours là, même quand rien n'est gagné.
 */
const SHOWN = 3;

export function BadgeRail({
  badges,
  labels,
}: {
  badges: ChildBadge[];
  labels: { title: string; earned: string; toEarn: string; all: string; none: string };
}) {
  const shown = badges.slice(0, SHOWN);

  return (
    <section className="ol-panel ol-badge-rail">
      <h2 className="ol-section-label">{labels.title}</h2>

      {shown.length === 0 ? (
        <p className="ol-card-meta">{labels.none}</p>
      ) : (
        <ul className="ol-badge-row">
          {shown.map((badge) => (
            <li
              className={`ol-badge-chip ${badge.earned ? 'ol-badge-chip--earned' : 'ol-badge-chip--locked'}`}
              key={badge.code}
            >
              <BadgeIcon name={badge.iconName} />
              <span className="ol-badge-chip__name">{badge.label}</span>
              <span className="ol-badge-chip__state">
                {badge.earned ? labels.earned : labels.toEarn}
              </span>
            </li>
          ))}
        </ul>
      )}

      <Link className="ol-link" href="/enfant/badges">
        {labels.all}
      </Link>
    </section>
  );
}
