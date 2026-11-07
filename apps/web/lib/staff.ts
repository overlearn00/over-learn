import { redirect } from 'next/navigation';
import type { Database } from '@over-learn/db';
import { requireParent, type ParentSession } from '@/lib/session';

/**
 * ACCÈS À L'ADMINISTRATION.
 *
 * Même avertissement que pour `lib/session.ts` : ce fichier n'est PAS la
 * barrière. Un visiteur qui forcerait `/admin` sans rôle verrait une page
 * vide, parce que la RLS ne lui rendrait aucune ligne de brouillon et que la
 * garde de statut refuserait ses écritures (OL032). La redirection ci-dessous
 * sert à ne pas lui montrer une interface qui ne lui servira à rien.
 *
 * Le rôle vient de `account_state()`, donc de la base, et non d'un cookie.
 */

export type StaffRole = Database['public']['Enums']['staff_role'];

/** L'équipe éditoriale : celle qui écrit et publie le contenu. */
export const EDITORIAL: StaffRole[] = ['admin', 'editor'];

export interface StaffSession extends ParentSession {
  role: StaffRole;
}

/**
 * Session d'un membre de l'équipe. Un compte sans rôle est renvoyé vers son
 * propre espace : lui afficher « accès refusé » lui apprendrait seulement
 * qu'une administration existe.
 */
export async function requireStaff(roles: StaffRole[] = EDITORIAL): Promise<StaffSession> {
  const session = await requireParent();
  const role = session.state.staff_role as StaffRole | null;

  if (!role || !roles.includes(role)) redirect('/espace-parent');

  return { ...session, role };
}
