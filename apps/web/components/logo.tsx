/**
 * LOGOTYPE — « Over’learn » en Fraunces, apostrophe en corail.
 *
 * La charte v2 ne retient aucun symbole : un logotype simple, lisible en petit,
 * dont la seule signature graphique est l'apostrophe colorée. Trois variantes
 * y figurent, selon le fond — papier, indigo, corail.
 *
 * Le NOM n'est pas écrit ici. Il arrive en propriété, lue depuis `ui_strings`
 * (clé `app.name`) par l'appelant. Deux raisons :
 *
 *   1. le nom reste à valider (INPI, domaine, stores). Écrit en dur, il faudrait
 *      le changer dans tous les écrans, et la charte dit explicitement qu'en cas
 *      de changement « seuls le logotype et les textes sont à modifier » ;
 *   2. c'est la règle « rien en dur » du projet, sans exception pour le nom du
 *      produit.
 *
 * L'apostrophe est détectée dans la chaîne et isolée. Si le nom n'en contient
 * pas (un autre nom demain, ou une langue qui l'écrit autrement), le logotype
 * s'affiche entier, sans apostrophe colorée et sans casser.
 */

export type LogoSurface = 'paper' | 'inverse' | 'accent';

const SURFACE_CLASS: Record<LogoSurface, string> = {
  paper: '',
  inverse: 'ol-logo--on-inverse',
  accent: 'ol-logo--on-accent',
};

/** Les deux apostrophes possibles : la typographique (celle du nom) et la droite. */
const APOSTROPHES = ['’', "'"];

export function Logo({
  name,
  surface = 'paper',
  display = false,
}: {
  /** Le nom du produit, venu de `ui_strings`. */
  name: string;
  surface?: LogoSurface;
  /** Grande taille : page d'accueil publique, écran de bienvenue. */
  display?: boolean;
}) {
  const index = APOSTROPHES.map((mark) => name.indexOf(mark)).find((at) => at >= 0) ?? -1;

  const className = ['ol-logo', SURFACE_CLASS[surface], display ? 'ol-logo--display' : '']
    .filter(Boolean)
    .join(' ');

  if (index < 0) {
    return <span className={className}>{name}</span>;
  }

  return (
    <span className={className}>
      {name.slice(0, index)}
      {/* `aria-hidden` serait une erreur : l'apostrophe fait partie du nom, et
          un lecteur d'écran doit l'entendre. Seule sa couleur change. */}
      <i className="ol-logo__mark">{name.slice(index, index + 1)}</i>
      {name.slice(index + 1)}
    </span>
  );
}
