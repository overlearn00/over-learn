import { MARQUE_TRACE, MARQUE_VIEWBOX } from '@over-learn/brand/web/marque';

/**
 * LE VERROU DE MARQUE — le symbole, puis « Over’learn » en Fraunces.
 *
 * CE QUI A CHANGÉ LE 2026-12-10. Ce fichier affirmait « la charte v2 ne retient
 * aucun symbole : un logotype simple ». C'était vrai la veille. Ibrahima a
 * choisi « la bulle qui parle » (lot O1, PR #98), et le site ne la portait qu'en
 * onglet de navigateur. Elle est maintenant DANS la page.
 *
 * LE SYMBOLE EST MONOCHROME, ET CE N'EST PAS UN DÉFAUT DE GÉNÉROSITÉ.
 *
 * La bulle est corail. Le projet réserve le corail au bouton qui fait avancer,
 * et à lui seul. Or les quatre endroits où ce composant est monté portent TOUS,
 * sur le même écran, un bouton corail — l'appel à l'action du site public, le
 * bouton principal d'un écran de l'application, « Se connecter » sur les écrans
 * d'authentification. Il n'existe donc, aujourd'hui, AUCUN écran du web où la
 * bulle corail n'entrerait pas en concurrence avec le geste de l'écran. Ce
 * n'est pas une préférence : c'est un relevé, et la barrière
 * `scripts/check-logo-accent.mjs` le tient à jour. Voir
 * `docs/adr/0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md`.
 *
 * Monochrome ne veut pas dire gris. Le tracé prend `currentColor`, donc
 * L'ENCRE DU MOT À CÔTÉ DE LUI — indigo sur le papier, papier sur l'indigo —
 * et chacune de ces encres vient déjà d'un token. Un verrou de marque dont le
 * symbole et le mot sont de la même encre, c'est exactement ce qu'on veut ; une
 * bulle corail posée à côté d'un mot indigo, c'est deux objets.
 *
 * La bulle EN COULEUR continue de vivre là où rien ne lui dispute l'œil : la
 * favicon, les icônes d'application, les documents. Ces fichiers sont déjà en
 * ligne et ce composant n'y touche pas.
 *
 * LE DESSIN N'EST PAS ÉCRIT ICI. `MARQUE_TRACE` est généré par
 * `packages/brand/scripts/build.mjs` depuis `packages/brand/geometrie.mjs`, et
 * la barrière `scripts/check-logo-tokens.mjs` le recalcule à chaque exécution
 * de `pnpm guards`. Recopier le chemin dans ce fichier en ferait une seconde
 * vérité, qui dériverait en silence le jour où la géométrie bouge.
 *
 * UN SEUL NOM ACCESSIBLE. Le symbole est `aria-hidden` : il ne porte aucun
 * texte de remplacement, pas même un `aria-label`. C'est le MOT qui porte le
 * nom du produit. Sans cela, un lecteur d'écran annoncerait « Over’learn
 * Over’learn » sur chaque en-tête — le symbole et le mot disent la même chose,
 * et seule l'une des deux voix doit parler.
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
  symbol = true,
}: {
  /** Le nom du produit, venu de `ui_strings`. */
  name: string;
  surface?: LogoSurface;
  /** Grande taille : page d'accueil publique, écran de bienvenue. */
  display?: boolean;
  /**
   * Le symbole, posé devant le mot. VRAI par défaut.
   *
   * À mettre à FAUX quand le même écran montre déjà le verrou ailleurs — le
   * pied de page du site public est le seul cas aujourd'hui. Une bulle répétée
   * en haut et en bas d'une même page n'est pas une identité deux fois plus
   * forte, c'est la même chose dite deux fois. Chaque emploi de `symbol={false}`
   * se déclare, avec sa raison, dans `scripts/check-logo-accent.mjs`.
   */
  symbol?: boolean;
}) {
  const index = APOSTROPHES.map((mark) => name.indexOf(mark)).find((at) => at >= 0) ?? -1;

  const className = ['ol-logo', SURFACE_CLASS[surface], display ? 'ol-logo--display' : '']
    .filter(Boolean)
    .join(' ');

  const mot =
    index < 0 ? (
      name
    ) : (
      <>
        {name.slice(0, index)}
        {/* `aria-hidden` serait une erreur : l'apostrophe fait partie du nom, et
            un lecteur d'écran doit l'entendre. Seule sa couleur change. */}
        <i className="ol-logo__mark">{name.slice(index, index + 1)}</i>
        {name.slice(index + 1)}
      </>
    );

  return (
    <span className={className}>
      {symbol ? (
        /* DÉCORATIF, et déclaré tel quel. `focusable="false"` en plus de
           `aria-hidden` : certains navigateurs mettent encore un `<svg>` dans
           l'ordre de tabulation, et un arrêt du clavier sur une image muette
           est un arrêt pour rien. */
        <svg
          aria-hidden="true"
          className="ol-logo__symbol"
          focusable="false"
          viewBox={MARQUE_VIEWBOX}
        >
          <path d={MARQUE_TRACE} fill="currentColor" fillRule="evenodd" />
        </svg>
      ) : null}
      <span className="ol-logo__word">{mot}</span>
    </span>
  );
}
