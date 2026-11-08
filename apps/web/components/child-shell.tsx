import type { ReactNode } from 'react';
import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';

/**
 * COQUILLE DU MODE ENFANT.
 *
 * Les maquettes d'Aïda décrivent un téléphone : une colonne, et une barre
 * d'onglets posée en bas de l'écran. C'est une autre enveloppe que `Shell`,
 * utilisée par les écrans parents et l'administration, et c'est voulu :
 *
 *  - PAS DE BARRE DU HAUT. Le sélecteur de langue et le bouton de déconnexion
 *    n'ont rien à faire sur l'écran d'un enfant. La langue est un réglage du
 *    compte ; la sortie passe par le code parental, en bas de l'accueil.
 *
 *  - SUR UN ÉCRAN LARGE, LA MAQUETTE EST CENTRÉE, pas étirée. Un accueil
 *    d'enfant qui occupe 1 280 px perd sa hiérarchie et ses cibles tactiles se
 *    dispersent. La largeur est bornée par un token (`child.measure`).
 *
 * `tab` dit quel onglet est actif. L'état n'est pas porté par la couleur seule :
 * `aria-current="page"` le dit aux lecteurs d'écran, et la graisse le dit à
 * ceux qui ne distinguent pas l'or de l'ivoire.
 */

export type ChildTab = 'home' | 'exercises' | 'courses' | 'progress';

interface TabDefinition {
  tab: ChildTab;
  href: string;
  labelKey: string;
}

const TABS: readonly TabDefinition[] = [
  { tab: 'home', href: '/enfant', labelKey: 'nav.tab.home' },
  { tab: 'exercises', href: '/enfant/entrainement', labelKey: 'nav.tab.exercises' },
  { tab: 'courses', href: '/enfant/lire', labelKey: 'nav.tab.courses' },
  { tab: 'progress', href: '/enfant/progres', labelKey: 'nav.tab.progress' },
];

export function ChildShell({
  t,
  tab,
  fixed = false,
  bare = false,
  children,
}: {
  t: Translator;
  tab: ChildTab;
  /**
   * Écran SANS barre d'onglets.
   *
   * La lecture occupe tout l'écran : la maquette d'Aïda ne montre aucune barre
   * sous le texte, et elle a raison — quatre destinations au bas d'une page de
   * lecture, c'est quatre façons de sortir pendant qu'on lit. La sortie est le
   * bouton « Retour », en haut, là où on l'attend.
   */
  bare?: boolean;
  /**
   * Écran à hauteur fixe, dont une zone intérieure défile.
   *
   * L'écran de lecture est le seul dans ce cas, et c'est la maquette qui le
   * demande : le compteur de pages reste en haut, l'action reste en bas, et
   * c'est le TEXTE qui défile entre les deux. Avec une page qui défile en
   * entier, « Passer aux questions » se trouve après trois écrans de texte, et
   * l'élève ne sait plus qu'il existe.
   */
  fixed?: boolean;
  children: ReactNode;
}) {
  return (
    <div
      className={['ol-child', fixed ? 'ol-child--fixed' : '', bare ? 'ol-child--bare' : '']
        .filter(Boolean)
        .join(' ')}
    >
      <a className="ol-skip-link" href="#contenu">
        {t('common.skipToContent')}
      </a>

      <main className="ol-child__main" id="contenu">
        {children}
      </main>

      {bare ? null : (
        <nav aria-label={t('nav.tabs.label')} className="ol-tabbar">
          <div className="ol-tabbar__inner">
            {TABS.map((item) => (
              <Link
                className="ol-tabbar__item"
                href={item.href}
                key={item.tab}
                {...(item.tab === tab ? { 'aria-current': 'page' as const } : {})}
              >
                {t(item.labelKey)}
              </Link>
            ))}
          </div>
        </nav>
      )}
    </div>
  );
}
