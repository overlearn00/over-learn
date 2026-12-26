import 'server-only';
import { createServiceClient, type Database, type SupabaseClient } from '@over-learn/db';
import { refusal, type Outcome } from '@/lib/admin-outcome';
import { appUrl } from '@/lib/env';
import { authErrorKey, rpcErrorKey } from '@/lib/errors';

/**
 * INVITER UN MEMBRE DE L'ÉQUIPE : la règle, écrite une fois pour la page du site
 * et pour les applications (ADR 0093).
 *
 * Par ADRESSE, et sans jamais choisir le mot de passe de quelqu'un. L'invitation
 * envoie un lien ; la personne pose son mot de passe elle-même, puis inscrit son
 * second facteur. Nous ne connaissons ni l'un ni l'autre.
 *
 * Pourquoi côté SERVEUR. `auth.admin.inviteUserByEmail` est une fonction
 * d'administration de GoTrue : elle exige la clé secrète, celle qui contourne la
 * RLS. Cette clé ne quitte pas le serveur.
 *
 * Pourquoi le rôle est ensuite attribué avec la session de l'ADMINISTRATEUR et
 * non avec la clé secrète : `grant_staff_role` vérifie `is_staff(['admin'])`, et
 * le trigger d'audit inscrit `auth.uid()` comme auteur. Passer par la clé
 * secrète ferait disparaître le nom de l'auteur du journal, et c'est justement
 * ce qu'on veut y lire.
 *
 * L'APPELANT A DÉJÀ VÉRIFIÉ qu'il parle à un administrateur, second facteur
 * compris : `requireStaff(['admin'])` sur la page, `adminEntry` pour une
 * application. La clé secrète n'est touchée qu'ensuite.
 */

export type StaffRole = Database['public']['Enums']['staff_role'];

const ROLES: readonly StaffRole[] = ['admin', 'editor', 'support', 'tutor'];

/**
 * Codes rendus par GoTrue quand l'adresse est DÉJÀ connue. Ce n'est pas un
 * échec : la personne a déjà un compte — parent de son côté, ou membre retiré
 * autrefois. Il n'y a rien à lui envoyer, seulement un rôle à lui donner.
 */
const ALREADY_KNOWN = new Set(['email_exists', 'user_already_exists']);

export function isStaffRole(value: unknown): value is StaffRole {
  return typeof value === 'string' && (ROLES as readonly string[]).includes(value);
}

/**
 * Où atterrit la personne invitée.
 *
 * Le lien ouvre une session, donc l'écran du mot de passe peut l'exiger. Une
 * fois le mot de passe posé, `/apres-connexion` voit un rôle sans second
 * facteur et l'emmène sur `/admin/securite` : le parcours va du courriel au
 * second facteur sans que personne ait à copier une URL.
 */
function invitationTarget(): string {
  return `${appUrl()}/auth/callback?next=${encodeURIComponent('/nouveau-mot-de-passe')}`;
}

export async function inviteStaff(
  client: SupabaseClient,
  { email, role }: { email: string; role: StaffRole },
  serviceClient: () => SupabaseClient = createServiceClient,
): Promise<Outcome> {
  const { error: inviteError } = await serviceClient().auth.admin.inviteUserByEmail(email, {
    redirectTo: invitationTarget(),
  });

  const alreadyKnown = inviteError !== null && ALREADY_KNOWN.has(inviteError.code ?? '');
  if (inviteError && !alreadyKnown) return refusal(authErrorKey(inviteError));

  // L'invitation a créé le compte : `grant_staff_role` trouve donc l'adresse.
  // Si l'attribution échouait malgré tout, le compte invité resterait sans
  // rôle — sans aucun droit, donc, et l'écran le dirait. On ne le supprime pas :
  // ce peut être une famille déjà installée.
  const { error } = await client.rpc('grant_staff_role', { p_email: email, p_role: role });
  if (error) return refusal(rpcErrorKey(error));

  return { ok: alreadyKnown ? 'admin.team.granted' : 'admin.team.invited' };
}
