import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import type { SupabaseClient } from '@over-learn/db';
import { getServerClient } from '@/lib/supabase';
import {
  ACTIVE_CHILD_COOKIE,
  ACTIVE_CHILD_SECONDS,
  cookieOptions,
  PARENT_UNLOCK_COOKIE,
  PARENT_UNLOCK_SECONDS,
  seal,
  unseal,
} from '@/lib/signed-cookie';

/**
 * Qui est connecté, où en est son compte, et quelles portes sont ouvertes.
 *
 * ATTENTION à ce que ce fichier n'est PAS : une barrière de sécurité. Les
 * redirections ci-dessous rendent le produit cohérent (on ne montre pas
 * l'espace parent à un compte qui n'a pas consenti), mais la vraie barrière est
 * la RLS, plus les triggers OL003/OL006 qui refusent l'écriture quoi qu'en
 * pense le navigateur. Si ces redirections disparaissaient, la base tiendrait
 * encore. C'est la règle du projet : la logique vit dans Postgres.
 */

export interface AccountState {
  display_name: string | null;
  locale: string;
  is_test_account: boolean;
  needs_consent: boolean;
  terms_version: string | null;
  privacy_version: string | null;
  needs_pin: boolean;
  children_count: number;
  max_children: number;
  can_add_child: boolean;
  staff_role: string | null;
  /** aal1 = mot de passe seul, aal2 = second facteur franchi. */
  aal: string;
  /** Membre d'équipe connecté sans second facteur : l'administration lui est fermée. */
  staff_needs_mfa: boolean;
  has_mfa_factor: boolean;
}

export interface ParentSession {
  client: SupabaseClient;
  userId: string;
  email: string | null;
  state: AccountState;
}

/** Session éventuelle, sans redirection : pour la page d'accueil publique. */
export async function getOptionalUser(): Promise<{
  client: SupabaseClient;
  userId: string | null;
  email: string | null;
}> {
  const client = await getServerClient();
  // getUser() et non getSession() : getUser valide le jeton auprès du serveur
  // d'authentification, alors que getSession se contente du cookie.
  const { data } = await client.auth.getUser();
  return { client, userId: data.user?.id ?? null, email: data.user?.email ?? null };
}

/** Session obligatoire. Sans elle, retour à l'écran de connexion. */
export async function requireParent(): Promise<ParentSession> {
  const client = await getServerClient();
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) redirect('/connexion');

  const { data: state, error: stateError } = await client.rpc('account_state');
  if (stateError || !state) {
    // Le compte existe côté authentification mais pas côté métier : on ne
    // devine pas, on renvoie à la connexion.
    redirect('/connexion');
  }

  return {
    client,
    userId: data.user.id,
    email: data.user.email ?? null,
    state: state as unknown as AccountState,
  };
}

/**
 * Session obligatoire ET mise en route terminée (consentement, puis code
 * parental). L'ordre compte : accepter les textes vient avant tout le reste.
 */
export async function requireOnboardedParent(): Promise<ParentSession> {
  const session = await requireParent();
  if (session.state.needs_consent) redirect('/bienvenue');
  if (session.state.needs_pin) redirect('/bienvenue/code');
  return session;
}

// ---------------------------------------------------------------- verrou parent
export async function isParentUnlocked(userId: string): Promise<boolean> {
  const store = await cookies();
  return unseal(store.get(PARENT_UNLOCK_COOKIE)?.value, userId) === 'ok';
}

export async function unlockParentArea(userId: string): Promise<void> {
  const store = await cookies();
  store.set(
    PARENT_UNLOCK_COOKIE,
    seal('ok', userId, PARENT_UNLOCK_SECONDS),
    cookieOptions(PARENT_UNLOCK_SECONDS),
  );
}

export async function lockParentArea(): Promise<void> {
  const store = await cookies();
  store.delete(PARENT_UNLOCK_COOKIE);
}

/**
 * Espace parent : session, mise en route faite, et code parental validé
 * récemment. `next` permet de revenir là où on allait après la saisie du code.
 */
export async function requireUnlockedParent(next?: string): Promise<ParentSession> {
  const session = await requireOnboardedParent();
  if (!(await isParentUnlocked(session.userId))) {
    const target = next
      ? `/espace-parent/verrou?next=${encodeURIComponent(next)}`
      : '/espace-parent/verrou';
    redirect(target);
  }
  return session;
}

// ----------------------------------------------------------------- enfant actif
/**
 * Le cookie ne contient QUE l'identifiant du profil : ni prénom, ni niveau.
 * Un cookie qui porterait le prénom d'un enfant serait une donnée personnelle
 * déposée sur l'appareil, lisible par toute personne qui l'ouvre.
 */
export async function getActiveChildId(userId: string): Promise<string | null> {
  const store = await cookies();
  return unseal(store.get(ACTIVE_CHILD_COOKIE)?.value, userId);
}

export async function setActiveChildId(userId: string, childId: string): Promise<void> {
  const store = await cookies();
  store.set(
    ACTIVE_CHILD_COOKIE,
    seal(childId, userId, ACTIVE_CHILD_SECONDS),
    cookieOptions(ACTIVE_CHILD_SECONDS),
  );
}

export async function clearActiveChildId(): Promise<void> {
  const store = await cookies();
  store.delete(ACTIVE_CHILD_COOKIE);
}

export interface ChildProfile {
  id: string;
  first_name: string;
  level_code: string;
  level_label: string;
}

/**
 * LES PROFILS DE LA FAMILLE — ceux de CE compte, et le filtre est écrit ici.
 *
 * La version précédente s'en remettait entièrement à la RLS, avec ce
 * commentaire : « cette requête ne peut pas rendre l'enfant d'un autre
 * compte ». C'était faux pour une personne, et cette personne existe.
 *
 * `children` porte DEUX politiques de lecture : `children_owner_all` (ses
 * propres enfants) et `children_select_staff` (toute la base, pour
 * l'assistance et l'administration des familles). Un compte qui est à la fois
 * une famille et un membre d'équipe — c'est le cas d'Ibrahima et d'Aïda —
 * remplit la seconde : « Qui joue ? » lui listait alors les prénoms et les
 * niveaux de TOUS les enfants du produit, et un clic l'installait en mode
 * enfant sur le profil d'un inconnu. Le prénom et le niveau sont les deux
 * seules données qu'on collecte sur un enfant : les montrer à un autre parent,
 * c'est les montrer en entier.
 *
 * Le filtre est donc explicite. La RLS reste la barrière — elle refuserait
 * toujours les tentatives, les lectures et les messages d'un enfant d'une
 * autre famille — mais une barrière qui dépend de l'absence d'un rôle n'est
 * pas une barrière : c'est une coïncidence.
 *
 * Trouvé en écrivant le test du verrou parental devant l'administration, qui
 * demande justement un compte famille ET équipe.
 */
export async function listChildren(
  client: SupabaseClient,
  userId: string,
  locale: string,
): Promise<ChildProfile[]> {
  const { data } = await client
    .from('children')
    .select('id, first_name, level_code, school_levels(label)')
    .eq('parent_id', userId)
    .order('created_at');

  return (data ?? []).map((row) => {
    const level = row.school_levels as { label: Record<string, string> } | null;
    return {
      id: row.id,
      first_name: row.first_name,
      level_code: row.level_code,
      level_label: level?.label?.[locale] ?? level?.label?.fr ?? row.level_code,
    };
  });
}

export async function getActiveChild(
  client: SupabaseClient,
  userId: string,
  locale: string,
): Promise<ChildProfile | null> {
  const childId = await getActiveChildId(userId);
  if (!childId) return null;
  const children = await listChildren(client, userId, locale);
  return children.find((child) => child.id === childId) ?? null;
}

/**
 * Adresse d'entrée en mode enfant qui REVIENT à la page demandée.
 *
 * Les écrans de l'enfant constatent que le verrou parental est encore ouvert et
 * délèguent sa fermeture à `/enfant/entrer`. Sans destination, l'enfant
 * retombait sur l'accueil — et perdait la page qu'il voulait ouvrir, par
 * exemple celle que lui propose « Reprendre une ressource ».
 *
 * Le chemin est passé par l'appelant parce qu'un composant serveur ne connaît
 * pas sa propre adresse. Il est validé à l'arrivée, pas ici : un contrôle fait
 * au départ ne protège pas d'un lien forgé.
 */
export function childEntryPath(back: string): string {
  return `/enfant/entrer?next=${encodeURIComponent(back)}`;
}
