import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import type { SupabaseClient } from '@over-learn/db';
import type { AvatarChoice } from '@/components/avatar';
import { getServerClient } from '@/lib/supabase';
import {
  ACTIVE_CHILD_COOKIE,
  ACTIVE_CHILD_SECONDS,
  CHILD_LOCK_COOKIE,
  CHILD_LOCK_SECONDS,
  cookieOptions,
  PARENT_UNLOCK_COOKIE,
  PARENT_UNLOCK_SECONDS,
  PASSWORD_LINK_COOKIE,
  PASSWORD_LINK_SECONDS,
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
  /**
   * Le fuseau du compte, `Europe/Paris` par défaut.
   *
   * Il sert à LIRE et à ÉCRIRE une heure saisie à la main : un champ
   * `datetime-local` ne porte aucun fuseau, et sans celui-ci une date de mise
   * en ligne réglée pour huit heures paraîtrait à neuf.
   */
  timezone: string;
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
  // Refermer l'espace parent, c'est aussi renoncer au lien de mot de passe
  // resté ouvert : l'adulte qui l'avait suivi n'est plus devant l'écran.
  store.delete(PASSWORD_LINK_COOKIE);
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

/**
 * La porte du code parental elle-même : session, et un code à vérifier.
 *
 * Elle ne demande PAS que les textes en vigueur soient acceptés. Quand une
 * nouvelle version est publiée pendant qu'un enfant joue, c'est à un adulte de
 * l'accepter : le code passe donc avant le consentement, et cette porte doit
 * pouvoir s'ouvrir entre les deux.
 */
export async function requireParentWithPin(): Promise<ParentSession> {
  const session = await requireParent();
  if (session.state.needs_pin) {
    redirect(session.state.needs_consent ? '/bienvenue' : '/bienvenue/code');
  }
  return session;
}

// ---------------------------------------------------- lien de mot de passe reçu
/**
 * CHOISIR UN MOT DE PASSE SANS DONNER L'ANCIEN : seulement après un lien reçu.
 *
 * Une session ouverte ne prouve pas qu'un adulte tient l'appareil : l'enfant
 * joue dans celle de son parent. Le lien, lui, prouve l'accès à la boîte du
 * compte. `/auth/callback` pose donc cette preuve quand GoTrue a accepté un
 * lien de réinitialisation ou d'invitation — ou `/auth/confirmer`, quand il a
 * fallu demander d'abord (ADR 0096) — et nulle part ailleurs ; la page ET
 * l'action la demandent, parce qu'une action serveur s'appelle sans passer par
 * la page.
 *
 * Elle vaut aussi sur un appareil en mode enfant : un parent doit pouvoir
 * suivre son lien sur la tablette familiale. Entrer (ou revenir) en mode enfant
 * l'efface.
 *
 * Sans elle : le code parental si un enfant a la main, sinon l'écran qui envoie
 * un nouveau lien — il sert autant au parent qu'à la personne invitée dans
 * l'équipe, qui n'a encore ni code ni ancien mot de passe.
 */
const PASSWORD_LINK_VALUE = 'password-link';

export function sealPasswordLink(userId: string): string {
  return seal(PASSWORD_LINK_VALUE, userId, PASSWORD_LINK_SECONDS);
}

export async function grantPasswordLink(userId: string): Promise<void> {
  const store = await cookies();
  store.set(PASSWORD_LINK_COOKIE, sealPasswordLink(userId), cookieOptions(PASSWORD_LINK_SECONDS));
}

/**
 * LE SECOND FACTEUR PASSE AVANT LE MOT DE PASSE (ADR 0096).
 *
 * Un compte qui a un second facteur ne change de mot de passe qu'après l'avoir
 * présenté : GoTrue l'exige, et le lien reçu n'ouvre qu'une session `aal1`. La
 * page demande donc le code d'abord, et l'action revérifie.
 */
export function owesSecondFactor(state: AccountState): boolean {
  return state.has_mfa_factor && state.aal !== 'aal2';
}

export async function requirePasswordLink(): Promise<ParentSession> {
  const session = await requireParent();
  const store = await cookies();
  if (unseal(store.get(PASSWORD_LINK_COOKIE)?.value, session.userId) === PASSWORD_LINK_VALUE) {
    return session;
  }

  if (await isChildLockEngaged(session.userId)) {
    redirect(`/espace-parent/verrou?next=${encodeURIComponent('/espace-parent/reglages')}`);
  }
  redirect('/mot-de-passe-oublie?e=auth.confirm.failed');
}

/** La preuve a servi : elle ne sert pas deux fois. */
export async function consumePasswordLink(): Promise<void> {
  const store = await cookies();
  store.delete(PASSWORD_LINK_COOKIE);
}

// ------------------------------------------------------- mode enfant engagé
/**
 * LE MARQUEUR « MODE ENFANT ENGAGÉ » — ce qui garde l'administration.
 *
 * Deux verrous, et ils ne répondent pas à la même question :
 *
 *  - le VERROU PARENTAL (`ol_parent_unlocked`, trente minutes) dit « un adulte
 *    a tapé le code il y a peu ». Il garde l'espace parent, et sa fenêtre
 *    courte est voulue : un téléphone posé sur la table redevient fermé ;
 *
 *  - ce MARQUEUR (`ol_child_lock`) dit « un enfant a eu la main sur ce
 *    navigateur, et aucun code n'a été tapé depuis ». Il garde
 *    l'administration.
 *
 * Pourquoi pas le premier pour les deux, comme dans la première version de la
 * PR 18 : l'administration est déjà derrière un second facteur (aal2), et la
 * menace qu'on ferme ici est le MODE ENFANT, pas le temps qui passe. Avec la
 * fenêtre de trente minutes, un éditeur qui travaillait dans `/admin` était
 * renvoyé au code toutes les demi-heures, et une action serveur envoyée après
 * l'expiration redirigeait vers le code — en perdant le formulaire en cours
 * (audit de la PR 18, point 4).
 *
 * Posé à chaque entrée en mode enfant (choix d'un profil, entrée par l'URL,
 * sortie du mode enfant), retiré par un code parental valide ou par le mot de
 * passe du compte, qui est une preuve plus forte. Signé et lié au compte comme
 * les deux autres : l'écrire à la main ne sert à rien, et un cookie d'un autre
 * compte ne vaut rien.
 */
export async function isChildLockEngaged(userId: string): Promise<boolean> {
  const store = await cookies();
  return unseal(store.get(CHILD_LOCK_COOKIE)?.value, userId) === 'engaged';
}

export async function engageChildLock(userId: string): Promise<void> {
  const store = await cookies();
  store.set(
    CHILD_LOCK_COOKIE,
    seal('engaged', userId, CHILD_LOCK_SECONDS),
    cookieOptions(CHILD_LOCK_SECONDS),
  );
}

export async function releaseChildLock(): Promise<void> {
  const store = await cookies();
  store.delete(CHILD_LOCK_COOKIE);
}

/**
 * UN ENFANT A-T-IL LA MAIN, SANS CODE DEPUIS ? La question que posent les gestes
 * d'adulte situés hors de l'espace parent : changer d'enfant, accepter une
 * nouvelle version des textes. Une connexion ordinaire répond non, sans code.
 */
export async function isChildAtScreen(userId: string): Promise<boolean> {
  return (await isChildLockEngaged(userId)) && !(await isParentUnlocked(userId));
}

/**
 * Un écran de l'enfant doit-il d'abord passer par `/enfant/entrer` ?
 *
 * Oui si l'espace parent est encore ouvert (le comportement d'avant), ET
 * désormais si le marqueur n'est pas posé. Sans la seconde condition, un
 * parent qui tape son code puis laisse expirer les trente minutes rendait le
 * téléphone à l'enfant sans que rien ne repose le marqueur : l'enfant arrivait
 * sur `/enfant` directement, et l'administration restait ouverte derrière lui.
 * Une page ne peut pas écrire de cookie ; elle constate, et le gestionnaire de
 * route écrit.
 */
export async function mustEnterChildMode(userId: string): Promise<boolean> {
  if (await isParentUnlocked(userId)) return true;
  return !(await isChildLockEngaged(userId));
}

/**
 * « Qui joue ? » : session, mise en route faite, et AUCUN enfant qui a la main.
 *
 * Changer d'enfant demande le code parental (décision d'Ibrahima, ADR 0076).
 * La page ET l'action qui enregistre le choix passent par ici : fermer la page
 * seule laisserait jouer un formulaire resté ouvert dans un onglet.
 *
 * C'est le marqueur qui décide, pas la fenêtre de trente minutes : un parent
 * qui se connecte, ou dont la fenêtre a expiré sans que personne ne joue,
 * choisit un profil sans code. Le code valide retire le marqueur, l'entrée en
 * mode enfant le repose — un second changement le redemande donc toujours.
 */
export async function requireChildSwitchAllowed(): Promise<ParentSession> {
  const session = await requireOnboardedParent();
  if (await isChildAtScreen(session.userId)) redirect('/espace-parent/verrou?next=/qui-joue');
  return session;
}

/**
 * Le consentement, première fois ou nouvelle version : session, et aucun enfant
 * qui a la main. L'accord porte sur les données de l'enfant ; ce n'est pas à
 * lui de le donner.
 *
 * Un compte sans code parental n'est pas renvoyé au verrou : il n'aurait rien à
 * y taper, et les deux écrans se renverraient l'un à l'autre.
 */
export async function requireConsentingParent(): Promise<ParentSession> {
  const session = await requireParent();
  if (!session.state.needs_pin && (await isChildAtScreen(session.userId))) {
    redirect('/espace-parent/verrou?next=/bienvenue');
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
  /**
   * L'avatar, tel que la base le rend (lot J) : le CHOIX et la TABLE DES
   * FORMES, c'est-à-dire exactement les deux paramètres de `<Avatar />`.
   *
   * `null` quand l'enfant n'a pas encore composé d'avatar — le cas le plus
   * fréquent au premier lancement. La carte affiche alors l'avatar par défaut,
   * sans rien calculer.
   */
  avatar: AvatarChoice | null;
  avatar_shapes: Record<string, string> | null;
}

/** Ce que `children_for_device()` et `child_for_device()` rendent, par profil. */
export interface DeviceChild {
  id: string;
  first_name: string;
  level_code: string;
  level_label: Record<string, string> | null;
  reading_preferences: unknown;
  /** Catégorie -> clé de pièce (`children.avatar`), ou `null`. */
  avatar: Record<string, string> | null;
  /**
   * Clé de pièce -> clé de forme, pour les pièces PORTÉES et PUBLIÉES, ou
   * `null`. La restriction au publié est faite en base : une pièce qu'Aïda a
   * retirée n'a plus de forme, donc ne se dessine plus — et c'est la base qui
   * en décide, pas un filtre recopié dans chaque client.
   */
  avatar_shapes: Record<string, string> | null;
}

/**
 * Le profil tel que la base le rend, traduit pour l'écran.
 *
 * `level_label` arrive en JSONB par langue, comme partout dans ce produit :
 * la langue d'AFFICHAGE vient du cookie et n'est pas forcément celle du compte
 * (`lib/i18n.ts`), donc c'est au client de choisir sa traduction. Repli sur le
 * français, puis sur le code du niveau — jamais rien de vide à l'écran.
 */
export function toChildProfile(row: DeviceChild, locale: string): ChildProfile {
  return {
    id: row.id,
    first_name: row.first_name,
    level_code: row.level_code,
    level_label: row.level_label?.[locale] ?? row.level_label?.fr ?? row.level_code,
    // Rendus tels quels : ce sont des CLÉS, pas du texte à traduire ni une
    // couleur à résoudre. Le dessin est l'affaire du composant.
    avatar: (row.avatar ?? null) as AvatarChoice | null,
    avatar_shapes: row.avatar_shapes ?? null,
  };
}

/**
 * LES PROFILS DE LA FAMILLE — ceux de CE compte, et c'est la BASE qui filtre.
 *
 * Deux versions ont précédé celle-ci. La première s'en remettait entièrement à
 * la RLS, avec ce commentaire : « cette requête ne peut pas rendre l'enfant
 * d'un autre compte ». C'était faux pour une personne, et cette personne
 * existe : `children` portait alors DEUX politiques de lecture, celle du parent
 * et celle de l'assistance, retirée depuis (ADR 0097). Un compte à la fois famille et équipe — Ibrahima, Aïda —
 * remplissait la seconde : « Qui joue ? » lui listait les prénoms et les
 * niveaux de TOUS les enfants du produit, et un clic l'installait en mode
 * enfant sur le profil d'un inconnu (audit de la PR 18, point 3).
 *
 * La seconde a donc écrit `.eq('parent_id', userId)` ici. C'était juste, mais
 * recopié à la main — ici, dans `selectChildAction`, puis dans la page de
 * progression. Trois copies, trois occasions d'en oublier une, et iOS en
 * aurait ajouté trois autres.
 *
 * `children_for_device()` porte ce filtre DANS SON CORPS, une fois, pour les
 * trois clients (ADR 0055). La RLS reste la barrière ; la fonction ajoute ce
 * que la RLS seule ne peut pas dire — de qui on parle.
 */
export async function listChildren(
  client: SupabaseClient,
  locale: string,
): Promise<ChildProfile[]> {
  const { data } = await client.rpc('children_for_device');
  const rows = (data ?? []) as unknown as DeviceChild[];
  return rows.map((row) => toChildProfile(row, locale));
}

export async function getActiveChild(
  client: SupabaseClient,
  userId: string,
  locale: string,
): Promise<ChildProfile | null> {
  const childId = await getActiveChildId(userId);
  if (!childId) return null;
  const { data } = await client.rpc('child_for_device', { p_child_id: childId });
  if (!data) return null;
  return toChildProfile(data as unknown as DeviceChild, locale);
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

/** L'accès est-il fermé ? La base tranche ; sans réponse d'elle, on ne l'affirme pas. */
export async function accessIsClosed(client: SupabaseClient): Promise<boolean> {
  const { data } = await client.rpc('access_state');
  return (data as { has_access?: boolean } | null)?.has_access === false;
}
