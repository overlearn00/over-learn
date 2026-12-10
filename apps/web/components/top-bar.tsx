import type { ReactNode } from 'react';
import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { AccountMenu } from '@/components/account-menu';
import { LanguageSelect } from '@/components/language-select';
import { Logo } from '@/components/logo';

/**
 * BARRE DU HAUT : le logotype une fois, et le compte à l'autre bout.
 *
 * Ce qui a changé au design v2, et pourquoi :
 *
 *  - LE VERROU DE MARQUE UNE SEULE FOIS PAR ÉCRAN. Il était à la fois ici et
 *    dans le titre de plusieurs pages. Deux fois le même nom à dix centimètres
 *    d'écart ne renforce pas une marque, il encombre le haut de l'écran. Depuis
 *    le lot O3, ce verrou porte aussi le SYMBOLE : la même règle vaut, et elle
 *    compte double — une bulle répétée se voit plus qu'un mot répété.
 *
 *  - LE CHOIX DE LANGUE EST COMPACT : un globe et une liste qui s'applique à la
 *    sélection, sans bouton « Enregistrer ». Ce bouton entrait en concurrence
 *    avec celui des formulaires de la page.
 *
 *  - LA SORTIE EST DANS UN MENU DE COMPTE, avec les deux destinations qu'on y
 *    cherche. Un bouton « Se déconnecter » posé en permanence à côté du
 *    sélecteur de langue est le bouton le plus facile à cliquer par erreur de
 *    toute l'application.
 *
 * `status` reçoit ce que l'administration affiche à côté du compte : rôle et
 * état du second facteur. La barre ne le compose pas elle-même — elle ne sait
 * pas qui la rend, et c'est très bien ainsi.
 */
export function TopBar({
  t,
  languages,
  locale,
  signedIn,
  childMode,
  locked,
  accountName,
  staffRole,
  status,
}: {
  t: Translator;
  languages: { code: string; label: string }[];
  locale: string;
  signedIn: boolean;
  childMode?: boolean | undefined;
  locked?: boolean | undefined;
  /** Nom affiché du compte, à défaut son adresse. Donnée, jamais une clé. */
  accountName?: string | null | undefined;
  /** Rôle d'équipe, s'il y en a un : ouvre l'entrée vers l'administration. */
  staffRole?: string | null | undefined;
  status?: ReactNode | undefined;
}) {
  return (
    <header className="ol-topbar">
      {/* Le verrou de marque : la bulle, puis « Over’learn » en Fraunces,
          apostrophe en corail. La bulle est MONOCHROME — de l'encre du mot —
          parce que le corail de l'écran est celui du bouton qui fait avancer
          (ADR 0085). Le nom lui-même vient de `ui_strings` : il reste à valider
          (INPI, domaine, stores), et la charte dit qu'en cas de changement
          « seuls le logotype et les textes sont à modifier ». */}
      <Link href={locked ? '/espace-parent/verrou' : signedIn ? '/espace-parent' : '/'}>
        <Logo name={t('app.name')} />
      </Link>

      <div className="ol-topbar__end">
        {status}

        {languages.length > 1 ? (
          <LanguageSelect
            label={t('common.language')}
            languages={languages}
            locale={locale}
            submitLabel={t('common.save')}
          />
        ) : null}

        {/* En mode enfant, aucune sortie de compte : elle passe par le code
            parental, sinon l'enfant déconnecterait son parent. */}
        {signedIn && !childMode ? (
          <AccountMenu locked={locked ?? false} name={accountName} staffRole={staffRole} t={t} />
        ) : null}
      </div>
    </header>
  );
}
