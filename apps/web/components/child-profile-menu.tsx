'use client';

import { useRef, useState } from 'react';
import Link from 'next/link';
import { Avatar, type AvatarChoice } from '@/components/avatar';
import { Icon } from '@/components/icon';
import { leaveChildModeAction } from '@/app/auth/actions';

/**
 * LE MENU DE PROFIL DE L'ÉLÈVE.
 *
 * Un seul déclencheur — l'avatar de l'enfant et son prénom, ce qu'il reconnaît
 * avant de savoir lire — et les cinq destinations derrière. Avant, c'étaient six
 * boutons alignés en bas de l'accueil : sur un téléphone, trois lignes sous le
 * contenu utile, et les deux gestes d'ADULTE y avaient exactement le même poids
 * visuel que « Mes badges ».
 *
 * L'ordre n'est pas alphabétique, il est par fréquence et par propriétaire :
 * d'abord ce que l'enfant ouvre souvent (confort de lecture, avatar, badges),
 * ensuite les deux gestes d'adulte, séparés.
 *
 * CE QUI N'EST PAS DANS CE MENU : « Besoin d'aide ? ». Elle reste un bouton
 * visible de l'accueil, sans détour. Une aide qu'il faut d'abord trouver ne
 * sert à personne, et c'est le seul lien de l'écran dont on peut avoir besoin
 * dans l'urgence. Un test le vérifie. « Sortir du mode enfant » referme le
 * verrou et redemande le code parental : c'est la seule façon de garantir qu'un
 * adulte est bien revenu devant l'écran.
 *
 * LE DÉCLENCHEUR EST UN VRAI BOUTON (revue de la phase D, point 13).
 *
 * Il reste un `<summary>` dans un `<details>` — donc la bascule marche SANS
 * JavaScript, ce qui compte : derrière le menu il y a la sortie du mode enfant,
 * et un parent ne doit jamais se retrouver enfermé parce qu'un script n'a pas
 * chargé. Mais `<summary>` n'a pas de rôle normalisé : les lecteurs d'écran
 * l'annonçaient comme un simple morceau de texte, sans dire qu'il ouvrait
 * quelque chose ni s'il était ouvert. On pose donc explicitement `role="button"`
 * et `aria-expanded`, tenu à jour par l'évènement `toggle` du navigateur — et
 * non par un clic intercepté, qui raterait l'ouverture au clavier.
 *
 * Échap referme et rend le focus au déclencheur : un menu qu'on ne peut fermer
 * qu'à la souris n'est pas utilisable au clavier.
 */
export function ChildProfileMenu({
  name,
  avatar,
  labels,
}: {
  name: string;
  avatar: { choice: AvatarChoice; shapes: Record<string, string> };
  /**
   * Les libellés, déjà traduits.
   *
   * Un composant client ne peut pas recevoir le traducteur : ce n'est pas une
   * valeur sérialisable. Les textes viennent donc de `ui_strings` côté serveur
   * et traversent la frontière comme des chaînes.
   */
  labels: {
    settings: string;
    avatar: string;
    badges: string;
    switchChild: string;
    exit: string;
  };
}) {
  const [open, setOpen] = useState(false);
  const trigger = useRef<HTMLElement>(null);
  const details = useRef<HTMLDetailsElement>(null);

  function close(): void {
    if (details.current) details.current.open = false;
    setOpen(false);
    trigger.current?.focus();
  }

  return (
    <details
      className="ol-menu ol-profile-menu"
      onKeyDown={(event) => {
        if (event.key === 'Escape' && open) {
          event.preventDefault();
          close();
        }
      }}
      onToggle={(event) => setOpen((event.currentTarget as HTMLDetailsElement).open)}
      ref={details}
    >
      {/* Le prénom est le nom accessible du bouton : l'avatar est décoratif, et
          « menu » tout court ne dirait rien à un lecteur d'écran. */}
      <summary aria-expanded={open} ref={trigger} role="button">
        <Avatar choice={avatar.choice} shapes={avatar.shapes} size="small" />
        {name}
        <Icon name="expand" />
      </summary>

      <div className="ol-menu__panel">
        <Link className="ol-menu__item" href="/enfant/reglages">
          <Icon name="settings" />
          {labels.settings}
        </Link>
        <Link className="ol-menu__item" href="/enfant/avatar">
          <Icon name="avatar" />
          {labels.avatar}
        </Link>
        <Link className="ol-menu__item" href="/enfant/badges">
          <Icon name="badges" />
          {labels.badges}
        </Link>

        {/* Les deux gestes d'adulte, après un filet. */}
        <p className="ol-menu__separator" />

        <Link className="ol-menu__item" href="/qui-joue">
          <Icon name="children" />
          {labels.switchChild}
        </Link>
        <form action={leaveChildModeAction}>
          {/* Un bouton, pas un lien : la sortie ÉCRIT (elle referme le verrou
              et oublie l'enfant actif). Il se présente comme les entrées qui
              l'entourent sans cesser d'être un bouton pour le lecteur
              d'écran. */}
          <button className="ol-menu__item" type="submit">
            <Icon name="signOut" />
            {labels.exit}
          </button>
        </form>
      </div>
    </details>
  );
}
