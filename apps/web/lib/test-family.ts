import 'server-only';
import { createServiceClient, type SupabaseClient } from '@over-learn/db';
import { refusal, type Outcome } from '@/lib/admin-outcome';
import { rpcErrorKey } from '@/lib/errors';

/**
 * CRÉER UNE FAMILLE DE TEST : la règle, écrite une fois pour la page du site et
 * pour les applications (ADR 0093).
 *
 * LA CLÉ DE SERVICE EST UTILISÉE ICI pour une seule raison : créer un compte
 * d'authentification. La base ne sait pas fabriquer un mot de passe utilisable
 * par GoTrue, et `grant_staff_role` dit déjà pourquoi on ne crée pas de compte à
 * la place de quelqu'un — ici, justement, il n'y a personne : le compte
 * n'appartient à aucune vraie famille, il sert à jouer un scénario.
 *
 * Quatre précautions autour de cet usage :
 *
 *   1. L'APPELANT A DÉJÀ VÉRIFIÉ qu'il parle à un administrateur, second facteur
 *      compris. La clé n'est donc pas une porte dérobée.
 *   2. Le reste du travail passe par la session de l'administrateur, pas par la
 *      clé : `setup_test_family` vérifie `is_staff()` elle-même.
 *   3. L'adresse est VÉRIFIÉE AVANT la création du compte. `createUser` accepte
 *      n'importe quelle adresse, y compris celle d'une famille réelle qui
 *      n'aurait pas encore de compte. La base répond
 *      (`test_account_email_allowed`) : la liste des domaines réservés est un
 *      réglage, et une copie dans le code divergerait.
 *   4. SI LA PRÉPARATION ÉCHOUE, LE COMPTE EST SUPPRIMÉ. Sans cela, un refus
 *      laisserait un compte sans profil, invisible dans l'administration, et
 *      l'adresse serait « déjà prise » pour toujours.
 */

/** Au plus trois enfants : une fratrie de test, pas une classe. */
export const MAX_TEST_CHILDREN = 3;

/**
 * Une ligne enfant telle qu'elle part vers la base.
 *
 * Signature d'index plutôt qu'un type fermé : `jsonb` est typé `Json` côté
 * client, et un objet sans signature d'index n'est pas assignable à `Json`.
 */
export interface TestChild {
  [key: string]: string;
  first_name: string;
  level_code: string;
}

export interface TestFamily {
  displayName: string;
  email: string;
  password: string;
  pin: string;
  children: TestChild[];
}

export async function createTestFamily(
  client: SupabaseClient,
  family: TestFamily,
  serviceClient: () => SupabaseClient = createServiceClient,
): Promise<Outcome> {
  if (family.children.length === 0) return refusal('admin.simulation.noChild');

  const { data: allowed, error: checkError } = await client.rpc('test_account_email_allowed', {
    p_email: family.email,
  });
  if (checkError) return refusal(rpcErrorKey(checkError));
  if (!allowed) return refusal('error.OL055');

  const service = serviceClient();

  // Compte confirmé d'emblée : un testeur n'a pas à relever une boîte pour
  // commencer, et le parcours d'inscription par courriel est déjà vérifié
  // ailleurs de bout en bout.
  const { data: created, error: authError } = await service.auth.admin.createUser({
    email: family.email,
    password: family.password,
    email_confirm: true,
  });
  if (authError || !created.user) return refusal('admin.simulation.emailTaken');

  const { error } = await client.rpc('setup_test_family', {
    p_user_id: created.user.id,
    p_display_name: family.displayName,
    p_pin: family.pin,
    p_children: family.children,
  });
  if (!error) return { ok: 'admin.simulation.created' };

  // Le refus de la préparation reste la réponse, que le ménage réussisse ou non :
  // la famille n'existe pas. Un ménage raté laisse un compte vide, et seul le
  // journal du serveur peut le dire — son identifiant, jamais son adresse.
  const { error: leftover } = await service.auth.admin.deleteUser(created.user.id);
  if (leftover) {
    console.error('[famille-test] compte vide non supprimé', created.user.id, leftover.code);
  }
  return refusal(rpcErrorKey(error));
}
