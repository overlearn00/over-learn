import { Award, Book, Compass, Flame, Medal, Sprout, Target } from 'lucide-react';

/**
 * L'ICÔNE D'UN BADGE.
 *
 * Séparée du registre `Icon`, et pour une raison de fond : `badges.icon_name`
 * est une DONNÉE. Aïda crée un badge depuis l'administration et choisit son
 * icône ; la liste n'est donc pas fermée comme celle de la navigation, et un
 * nom inconnu de ce fichier ne doit pas casser l'écran.
 *
 * D'où le repli : une médaille générique. Un badge s'affiche toujours avec une
 * image — c'est tout l'objet d'un badge — même quand son nom d'icône n'a pas
 * encore de dessin ici. Le jour où un illustrateur livre, les dessins se
 * branchent sur les mêmes noms.
 *
 * Le SVG est `aria-hidden` : le nom du badge est à côté, venu de la base. Une
 * icône qui porterait le sens à elle seule serait intraduisible et muette pour
 * un lecteur d'écran.
 */
const BADGE_ICONS = {
  sprout: Sprout,
  target: Target,
  compass: Compass,
  flame: Flame,
  book: Book,
  medal: Medal,
} as const;

export function BadgeIcon({ name }: { name: string }) {
  const Glyph = BADGE_ICONS[name as keyof typeof BADGE_ICONS] ?? Award;
  return (
    <span aria-hidden="true" className="ol-badge-icon">
      {/* Pas de taille passée au composant : elle viendrait en pixels, et la
          charte veut un token. C'est le conteneur qui dimensionne le SVG. */}
      <Glyph absoluteStrokeWidth />
    </span>
  );
}
