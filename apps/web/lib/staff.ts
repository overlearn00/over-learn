import { redirect } from 'next/navigation';
import type { Database } from '@over-learn/db';
import { isChildLockEngaged, requireParent, type ParentSession } from '@/lib/session';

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
 *
 * UNE EXCEPTION À CET AVERTISSEMENT, depuis la revue de la phase D : le
 * VERROU PARENTAL, lui, est bien tenu ici. Il ne protège pas des données —
 * ce sont celles du membre d'équipe, et sa session est la sienne — il protège
 * de l'ENFANT QUI A LE TÉLÉPHONE. Aucune RLS ne peut faire la différence entre
 * un parent et son enfant derrière la même session ; seule la présence du
 * cookie signé la fait. `requireAdultAtScreen` est donc une vraie barrière,
 * et c'est pour cela qu'elle vérifie la SIGNATURE du cookie et pas seulement
 * sa présence, contrairement au proxy.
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
/**
 * LE MODE ENFANT FERME L'ADMINISTRATION.
 *
 * Défaut relevé à la revue de la phase D : après « Sortir du mode enfant », le
 * code parental était redemandé pour l'espace parent — et pas pour `/admin`.
 * La session d'équipe était toujours en aal2, `is_staff()` répondait vrai, et
 * taper l'adresse à la main ouvrait l'administration : les familles, le
 * contenu, les comptes d'équipe.
 *
 * Le second facteur prouve QUI s'est connecté, pas qui est devant l'écran
 * maintenant. Ce qui répond à la seconde question, c'est le marqueur « mode
 * enfant engagé » : posé dès qu'un enfant a eu la main sur ce navigateur,
 * retiré par le code parental.
 *
 * PAS LA FENÊTRE DE TRENTE MINUTES du verrou parental (audit de la PR 18,
 * point 4). La première version s'appuyait sur elle : un éditeur qui
 * travaillait dans `/admin` sans jamais avoir lancé le mode enfant était
 * renvoyé au code toutes les demi-heures, et une action serveur envoyée après
 * l'expiration redirigeait — en perdant le formulaire. La menace est le mode
 * enfant, pas le temps qui passe : l'administration est déjà derrière un
 * second facteur.
 *
 * `next` ramène à la page demandée après la saisie du code.
 */
async function requireAdultAtScreen(session: ParentSession, next: string): Promise<void> {
  if (!(await isChildLockEngaged(session.userId))) return;
  redirect(`/espace-parent/verrou?next=${encodeURIComponent(next)}`);
}

export async function requireStaff(
  roles: StaffRole[] = EDITORIAL,
  next = '/admin',
): Promise<StaffSession> {
  const session = await requireParent();
  const role = session.state.staff_role as StaffRole | null;

  if (!role) redirect('/espace-parent');

  // Le rôle existe mais la session est en aal1 : la base refuserait tout, et
  // l'écran afficherait des listes vides sans expliquer pourquoi.
  if (session.state.staff_needs_mfa) redirect(MFA_PATH);

  if (!roles.includes(role)) redirect('/espace-parent');

  await requireAdultAtScreen(session, next);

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

  // Le mode enfant ferme AUSSI l'écran de sécurité, avant le second facteur :
  // il inscrit un facteur et montre sa clé. Un enfant qui a le téléphone ne
  // doit pas pouvoir y arriver, même si la session est en aal1.
  await requireAdultAtScreen(session, MFA_PATH);

  return { ...session, role };
}
