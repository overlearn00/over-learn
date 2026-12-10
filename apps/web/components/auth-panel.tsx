import type { Translator } from '@over-learn/i18n';
import { Logo } from '@/components/logo';

/**
 * PANNEAU DE MARQUE DES ÉCRANS DE CONNEXION.
 *
 * Sur un grand écran, le formulaire occupe la moitié droite et ce panneau la
 * moitié gauche : le verrou de marque en grand, la promesse, et la phrase qui
 * dit ce qu'on attend de la personne — un compte pour le parent, un profil par
 * enfant.
 *
 * Sous 1 024 px il disparaît (`globals.css`). Ce n'est pas une perte : sur un
 * téléphone, tout ce qui précède le premier champ repousse le formulaire, et
 * quelqu'un qui ouvre `/connexion` vient se connecter.
 *
 * Le panneau ne porte AUCUN bouton. L'écran a déjà son action — « Se
 * connecter » — et la charte veut une seule couleur d'accent par écran.
 *
 * C'EST AUSSI POURQUOI LA BULLE Y EST MONOCHROME, et c'est le cas qui a failli
 * passer pour une exception : ce panneau n'a pas de bouton, donc la bulle
 * corail ne semblait gêner personne. Mais « un seul accent » se compte par
 * ÉCRAN, et l'écran, ici, c'est le panneau PLUS le formulaire — où « Se
 * connecter » est en corail, à quelques centimètres. Voir ADR 0085.
 */
export function AuthPanel({ t }: { t: Translator }) {
  return (
    <aside className="ol-auth__panel">
      <div className="ol-stack">
        {/* LE SYMBOLE N'EST PAS ICI, et c'est une capture d'écran qui l'a
            montré. À 1 280 px, l'écran de connexion porte DEUX verrous : celui
            de la barre du haut et celui de ce panneau. Deux bulles à vingt
            centimètres l'une de l'autre, c'est le bruit que ce lot voulait
            éviter.

            Pourquoi c'est le PANNEAU qui cède et non la barre : sous 1 024 px
            ce panneau n'existe pas (`globals.css`), et la barre du haut, elle,
            est là à toutes les largeurs. Le symbole appartient donc à la
            COQUILLE, pas au contenu — même règle que le pied de page du site
            public. Déclaré dans `scripts/check-logo-accent.mjs`. */}
        <p>
          <Logo display name={t('app.name')} surface="inverse" symbol={false} />
        </p>
        <p className="ol-auth__tagline">{t('welcome.tagline')}</p>
        <p className="ol-prose">{t('site.auth.panel.body')}</p>
      </div>
    </aside>
  );
}
