import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { Avatar, type AvatarChoice } from '@/components/avatar';
import { Icon } from '@/components/icon';
import { leaveChildModeAction } from '@/app/auth/actions';

/**
 * LE MENU DE PROFIL DE L'ÉLÈVE.
 *
 * Avant : six boutons alignés en bas de l'accueil — aide, confort de lecture,
 * avatar, badges, changer d'enfant, sortir. Sur un téléphone, ils occupaient
 * trois lignes sous le contenu utile, et les deux derniers, qui sont des
 * gestes d'ADULTE, avaient exactement le même poids visuel que « Mes badges ».
 *
 * Maintenant : un seul déclencheur — l'avatar de l'enfant et son prénom, ce
 * qu'il reconnaît avant de savoir lire — et les six destinations derrière.
 *
 * L'ordre n'est pas alphabétique, il est par fréquence et par propriétaire :
 * d'abord ce que l'enfant ouvre souvent (confort de lecture, avatar, badges),
 * ensuite les deux gestes d'adulte, séparés.
 *
 * CE QUI N'EST PAS DANS CE MENU : « Besoin d'aide ? ». Elle reste un bouton
 * visible de l'accueil, sans détour. Une aide qu'il faut d'abord trouver ne
 * sert à personne, et c'est le seul lien de l'écran dont on peut avoir besoin
 * dans l'urgence. Un test le vérifie. « Sortir du mode
 * enfant » referme le verrou et redemande le code parental : c'est la seule
 * façon de garantir qu'un adulte est bien revenu devant l'écran.
 *
 * Un `<details>`, comme le menu de compte : il s'ouvre au clavier, s'annonce
 * comme dépliable, et marche sans JavaScript.
 */
export function ChildProfileMenu({
  t,
  name,
  avatar,
}: {
  t: Translator;
  name: string;
  avatar: { choice: AvatarChoice; shapes: Record<string, string> };
}) {
  return (
    <details className="ol-menu ol-profile-menu">
      {/* Le prénom est le nom accessible du menu : l'avatar est décoratif, et
          « menu » tout court ne dirait rien à un lecteur d'écran. */}
      <summary>
        <Avatar choice={avatar.choice} shapes={avatar.shapes} size="small" />
        {name}
        <Icon name="expand" />
      </summary>

      <div className="ol-menu__panel">
        <Link className="ol-menu__item" href="/enfant/reglages">
          <Icon name="settings" />
          {t('child.settings.menu')}
        </Link>
        <Link className="ol-menu__item" href="/enfant/avatar">
          <Icon name="avatar" />
          {t('avatar.menu')}
        </Link>
        <Link className="ol-menu__item" href="/enfant/badges">
          <Icon name="badges" />
          {t('badges.menu')}
        </Link>

        {/* Les deux gestes d'adulte, après un filet. */}
        <p className="ol-menu__separator" />

        <Link className="ol-menu__item" href="/qui-joue">
          <Icon name="children" />
          {t('child.switch')}
        </Link>
        <form action={leaveChildModeAction}>
          {/* Un bouton, pas un lien : la sortie ÉCRIT (elle referme le verrou
              et oublie l'enfant actif). Il se présente comme les entrées qui
              l'entourent sans cesser d'être un bouton pour le lecteur
              d'écran. */}
          <button className="ol-menu__item" type="submit">
            <Icon name="signOut" />
            {t('child.home.exit')}
          </button>
        </form>
      </div>
    </details>
  );
}
