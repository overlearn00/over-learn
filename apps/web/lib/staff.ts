import { redirect } from 'next/navigation';
import type { Database } from '@over-learn/db';
import { requireParent, type ParentSession } from '@/lib/session';

/**
 * ACCÈS À L'ADMINISTRATION.
 *
 * Même avertissement que pour `lib/session.ts` : ce fichier n'est PAS la
 * barrière. La vraie barrière est `is_staff()` en base, qui depuis la phase 3d
 * ne rend vrai que si la session a franchi un second facteur. Un membre
 * d'équipe connecté avec son seul mot de passe ne verrait aucun brouillon et
 * n'écrirait rien, même si ces redirections disparaissaient.
 *
 * Ce que ce fichier apporte : emmener la personne au bon endroit. Un membre
 * d'équipe sans second facteur doit arriver sur l'écran d'inscription du
 * facteur — pas sur son espace parent, où il chercherait longtemps.
 */

export type StaffRole = Database['public']['Enums']['staff_role'];

/** L'équipe éditoriale : celle qui écrit et publie le contenu. */
export const EDITORIAL: StaffRole[] = ['admin', 'editor'];

/** L'écran où l'on inscrit ou vérifie son second facteur. */
export const MFA_PATH = '/admin/securite';

export interface StaffSession extends ParentSession {
  role: StaffRole;
}

/**
 * Session d'un membre de l'équipe, second facteur franchi.
 *
 * Un compte sans rôle est renvoyé vers son propre espace : lui afficher
 * « accès refusé » lui apprendrait seulement qu'une administration existe.
 */
export async function requireStaff(roles: StaffRole[] = EDITORIAL): Promise<StaffSession> {
  const session = await requireParent();
  const role = session.state.staff_role as StaffRole | null;

  if (!role) redirect('/espace-parent');

  // Le rôle existe mais la session est en aal1 : la base refuserait tout, et
  // l'écran afficherait des listes vides sans expliquer pourquoi.
  if (session.state.staff_needs_mfa) redirect(MFA_PATH);

  if (!roles.includes(role)) redirect('/espace-parent');

  return { ...session, role };
}

/**
 * Session d'un membre de l'équipe, AVANT le second facteur.
 *
 * Réservée à l'écran de sécurité lui-même : c'est le seul qui doit s'ouvrir à
 * une session en aal1, puisque c'est lui qui la fait passer en aal2.
 */
export async function requireStaffPendingMfa(): Promise<StaffSession> {
  const session = await requireParent();
  const role = session.state.staff_role as StaffRole | null;

  if (!role) redirect('/espace-parent');

  return { ...session, role };
}
