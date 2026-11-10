import type { Translator } from '@over-learn/i18n';
import { Logo } from '@/components/logo';

/**
 * PANNEAU DE MARQUE DES ÉCRANS DE CONNEXION.
 *
 * Sur un grand écran, le formulaire occupe la moitié droite et ce panneau la
 * moitié gauche : le logotype, la promesse, et la phrase qui dit ce qu'on
 * attend de la personne — un compte pour le parent, un profil par enfant.
 *
 * Sous 1 024 px il disparaît (`globals.css`). Ce n'est pas une perte : sur un
 * téléphone, tout ce qui précède le premier champ repousse le formulaire, et
 * quelqu'un qui ouvre `/connexion` vient se connecter.
 *
 * Le panneau ne porte AUCUN bouton. L'écran a déjà son action — « Se
 * connecter » — et la charte veut une seule couleur d'accent par écran.
 */
export function AuthPanel({ t }: { t: Translator }) {
  return (
    <aside className="ol-auth__panel">
      <div className="ol-stack">
        <p>
          <Logo display name={t('app.name')} surface="inverse" />
        </p>
        <p className="ol-auth__tagline">{t('welcome.tagline')}</p>
        <p className="ol-prose">{t('site.auth.panel.body')}</p>
      </div>
    </aside>
  );
}
