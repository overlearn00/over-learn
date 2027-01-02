'use client';

import { useEffect } from 'react';
import { useRouter } from 'next/navigation';
import { rememberTimezoneAction } from '@/app/qui-joue/actions';

/**
 * LE FUSEAU DE L'APPAREIL, DIT À LA BASE QUAND LE COMPTE S'OUVRE (ADR 0100).
 *
 * Seul le navigateur le connaît : le serveur ne voit qu'une adresse IP. Il n'appelle que
 * si le fuseau diffère de celui du compte, et la base décide de le garder ou non.
 *
 * Posé sur les trois écrans par lesquels une famille entre (« Qui joue ? », l'accueil de
 * l'enfant, l'espace parent), et PAS dans l'administration : un formulaire ouvert y porte
 * une heure de publication écrite dans le fuseau du compte, qui ne doit pas changer
 * pendant qu'on le remplit.
 *
 * Un échec se tait : il n'empêche pas d'entrer, et la prochaine ouverture réessaie.
 */
export function FamilyTimezone({ known }: { known: string }) {
  const router = useRouter();

  useEffect(() => {
    const device = Intl.DateTimeFormat().resolvedOptions().timeZone;
    if (!device || device === known) return;

    rememberTimezoneAction(device)
      // L'écran affiché a été calculé dans l'ancien fuseau : la série et l'exercice du jour
      // peuvent changer.
      .then((kept) => {
        if (kept && kept !== known) router.refresh();
      })
      .catch(() => undefined);
  }, [known, router]);

  return null;
}
