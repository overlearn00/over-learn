'use client';

import { useEffect, useRef, useState } from 'react';
import type { ReactNode } from 'react';
import { Icon } from '@/components/icon';

/**
 * LA NAVIGATION DU SITE PUBLIC, REPLIABLE SOUS 768 px.
 *
 * Avant : la barre faisait 170 px sur trois lignes à 375 px — logotype, puis
 * globe et langue, puis connexion et appel à l'action — et les quatre
 * rubriques n'apparaissaient tout simplement pas. Un visiteur sur téléphone
 * voyait un quart de son écran occupé par un en-tête qui ne menait nulle part.
 *
 * Maintenant : une ligne (le logotype et un bouton), et tout le reste dans un
 * panneau qui se déplie.
 *
 * CE QUI FAIT QU'IL EST UTILISABLE AU CLAVIER, et qui ne se voit pas :
 *
 *  - `aria-expanded` sur le bouton : un lecteur d'écran annonce « réduit » ou
 *    « développé » avant qu'on appuie, pas après ;
 *  - `Échap` referme et REND LE FOCUS AU BOUTON. Sans ce retour, le focus
 *    retombe au début du document et l'on recommence le parcours ;
 *  - le focus est retenu dans le panneau tant qu'il est ouvert. Tabuler
 *    au-delà du dernier lien revient au premier : un panneau posé par-dessus
 *    la page ne doit pas laisser tabuler dans ce qu'il recouvre, sinon on
 *    suit un focus invisible ;
 *  - au-dessus de 768 px, le bouton disparaît (CSS) et le panneau redevient
 *    une barre ordinaire. Aucun état à remettre à zéro : `open` ne sert qu'à
 *    la version repliée, et le CSS ignore l'attribut sur grand écran.
 */
export function SiteNav({
  label,
  children,
}: {
  /** Nom accessible de la navigation ET du bouton qui l'ouvre. */
  label: string;
  children: ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const panel = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;

    function onKey(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        setOpen(false);
        button.current?.focus();
        return;
      }

      if (event.key !== 'Tab' || !panel.current) return;

      // Piège à focus : la liste est recalculée à chaque tabulation plutôt que
      // mémorisée, parce que le panneau contient une liste de langues dont le
      // contenu peut changer, et qu'une liste figée enverrait le focus sur un
      // élément disparu.
      const focusable = panel.current.querySelectorAll<HTMLElement>(
        'a[href], button:not([disabled]), select, input, [tabindex]:not([tabindex="-1"])',
      );
      if (focusable.length === 0) return;

      const first = focusable[0]!;
      const last = focusable[focusable.length - 1]!;
      const active = document.activeElement;

      if (event.shiftKey && (active === first || active === button.current)) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && active === last) {
        event.preventDefault();
        first.focus();
      }
    }

    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [open]);

  return (
    <div className="ol-site-nav-zone" data-open={open ? 'true' : 'false'}>
      <button
        aria-controls="navigation-du-site"
        aria-expanded={open}
        aria-label={label}
        className="ol-site-nav__toggle"
        onClick={() => setOpen((was) => !was)}
        ref={button}
        type="button"
      >
        <Icon large name={open ? 'close' : 'menu'} />
      </button>

      <div className="ol-site-nav__panel" id="navigation-du-site" ref={panel}>
        {children}
      </div>
    </div>
  );
}
