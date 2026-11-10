import type { ReactNode } from 'react';
import { redirect } from 'next/navigation';
import { isChildLockEngaged, requireParent } from '@/lib/session';

/**
 * LE MODE ENFANT FERME TOUTE L'ADMINISTRATION.
 *
 * Ce n'est pas la seule barrière, et c'est voulu : `requireStaff()` la pose
 * aussi, page par page, et c'est elle qui connaît le rôle et le second
 * facteur. Pourquoi alors un `layout` en plus ?
 *
 * Parce qu'une barrière qu'il faut PENSER à écrire dans chaque nouvelle page
 * est une barrière qui manquera un jour. `/admin` compte déjà une vingtaine
 * d'écrans ; la vingt-et-unième page qui oublierait `requireStaff()` — ou qui
 * appellerait `requireStaffPendingMfa()` sans y penser — s'ouvrirait sans
 * code. Ici, le contrôle est posé par le ROUTEUR, avant le rendu de n'importe
 * quel enfant de `/admin`, et il n'y a rien à se rappeler.
 *
 * Le défaut qu'il ferme (revue de la phase D, point 14) : après « Sortir du
 * mode enfant », l'écran du code parental s'affichait, mais taper `/admin`
 * ouvrait l'administration sans code — la session d'équipe était toujours en
 * aal2, et plus rien ne demandait le code.
 *
 * Ce qu'il vérifie : le marqueur signé « mode enfant engagé », et non la
 * fenêtre de trente minutes du verrou parental — l'administration est déjà
 * derrière un second facteur, et la menace est le mode enfant, pas le temps
 * qui passe (audit de la PR 18, point 4 ; le détail est dans `lib/staff.ts`).
 *
 * Ce layout ne vérifie QUE ce marqueur. Le rôle, le second facteur et la
 * redirection vers l'inscription du facteur restent dans `lib/staff.ts` : les
 * dupliquer ici les ferait diverger, et un membre d'équipe sans second facteur
 * doit arriver sur `/admin/securite`, qui est justement sous ce layout.
 */
export default async function AdminLayout({ children }: { children: ReactNode }) {
  const session = await requireParent();

  if (await isChildLockEngaged(session.userId)) {
    redirect(`/espace-parent/verrou?next=${encodeURIComponent('/admin')}`);
  }

  return <>{children}</>;
}
