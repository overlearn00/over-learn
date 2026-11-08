'use server';

import { redirect } from 'next/navigation';
import { createServiceClient } from '@over-learn/db';
import { rpcErrorKey } from '@/lib/errors';
import { SECONDS_PER_DAY } from '@/lib/simulation';
import { requireStaff } from '@/lib/staff';

/**
 * LES TROIS GESTES DE LA SIMULATION.
 *
 * LA CLÉ DE SERVICE EST UTILISÉE ICI, et c'est le seul endroit de
 * l'administration où cela arrive. Raison : créer un compte
 * d'authentification. La base ne sait pas fabriquer un mot de passe utilisable
 * par GoTrue, et `grant_staff_role` dit déjà pourquoi on ne crée pas de compte
 * à la place de quelqu'un — ici, justement, il n'y a personne : le compte
 * n'appartient à aucune vraie famille, il sert à jouer un scénario.
 *
 * Trois précautions autour de cet usage :
 *
 *   1. `requireStaff(['admin'])` AVANT tout. La clé n'est donc pas une porte
 *      dérobée : il faut déjà être administrateur, second facteur compris.
 *   2. Le reste du travail passe par la session de l'administrateur, pas par
 *      la clé : `setup_test_family` vérifie `is_staff()` elle-même. La clé
 *      sert à UNE chose, créer le compte, et s'arrête là.
 *   3. SI LA PRÉPARATION ÉCHOUE, LE COMPTE EST SUPPRIMÉ. Sans cela, un refus
 *      (code à trois chiffres, aucun enfant) laisserait un compte
 *      d'authentification sans profil, invisible dans l'administration et
 *      impossible à reprendre : l'adresse serait « déjà prise » pour toujours.
 *
 * ET DEPUIS L'AUDIT DE LA PHASE 4, UNE QUATRIÈME : l'adresse est VÉRIFIÉE
 * AVANT la création du compte. `createUser` accepte n'importe quelle adresse —
 * y compris celle d'une famille réelle qui n'aurait pas encore de compte, ou
 * une adresse de production saisie par erreur. La vérification est demandée à
 * la base (`test_account_email_allowed`), pas écrite ici : la liste des
 * domaines réservés est un réglage, et une liste recopiée dans le code
 * divergerait le jour où quelqu'un le change.
 *
 * Elle vient avant `createUser` et non après : un refus prononcé après la
 * création laisserait un compte GoTrue orphelin et une adresse « déjà prise ».
 */

const PAGE = '/admin/simulation';

/** Au plus trois enfants depuis cet écran : une fratrie de test, pas une classe. */
const MAX_CHILDREN = 3;

/**
 * Une ligne enfant telle qu'elle part vers la base.
 *
 * Signature d'index plutôt qu'un type fermé : `jsonb` est typé `Json` côté
 * client, et un objet sans signature d'index n'est pas assignable à `Json`.
 */
interface ChildInput {
  [key: string]: string;
  first_name: string;
  level_code: string;
}

function readChildren(formData: FormData): ChildInput[] {
  const children: ChildInput[] = [];

  for (let index = 1; index <= MAX_CHILDREN; index += 1) {
    const firstName = String(formData.get(`child_${index}_name`) ?? '').trim();
    const levelCode = String(formData.get(`child_${index}_level`) ?? '').trim();

    // Prénom vide = cette ligne n'est pas remplie. Un formulaire à trois
    // lignes dont on n'utilise qu'une ne doit pas obliger à vider les deux
    // autres.
    if (firstName.length > 0 && levelCode.length > 0) {
      children.push({ first_name: firstName, level_code: levelCode });
    }
  }

  return children;
}

export async function createTestFamilyAction(formData: FormData): Promise<void> {
  const displayName = String(formData.get('display_name') ?? '').trim();
  const email = String(formData.get('email') ?? '').trim();
  const password = String(formData.get('password') ?? '');
  const pin = String(formData.get('pin') ?? '').trim();
  const children = readChildren(formData);

  if (displayName.length === 0 || email.length === 0 || password.length === 0) {
    redirect(`${PAGE}?e=error.generic`);
  }

  if (children.length === 0) redirect(`${PAGE}?e=admin.simulation.noChild`);

  const { client } = await requireStaff(['admin']);

  // AVANT toute création : l'adresse est-elle dans un domaine réservé aux
  // comptes de test ? La base répond, et refuse aussi si les outils de
  // simulation sont fermés sur cet environnement.
  const { data: allowed, error: checkError } = await client.rpc('test_account_email_allowed', {
    p_email: email,
  });

  if (checkError) redirect(`${PAGE}?e=${rpcErrorKey(checkError)}`);
  if (!allowed) redirect(`${PAGE}?e=error.OL055`);

  const service = createServiceClient();

  // Compte confirmé d'emblée : un testeur n'a pas à relever une boîte pour
  // commencer, et le parcours d'inscription par courriel est déjà vérifié
  // ailleurs de bout en bout.
  const { data: created, error: authError } = await service.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
  });

  if (authError || !created.user) {
    redirect(`${PAGE}?e=admin.simulation.emailTaken`);
  }

  const { error } = await client.rpc('setup_test_family', {
    p_user_id: created.user.id,
    p_display_name: displayName,
    p_pin: pin,
    p_children: children,
  });

  if (error) {
    await service.auth.admin.deleteUser(created.user.id);
    redirect(`${PAGE}?e=${rpcErrorKey(error)}`);
  }

  redirect(`${PAGE}?ok=admin.simulation.created`);
}

/**
 * Déplacer l'heure d'un compte de test.
 *
 * Le décalage est ABSOLU : « 7 » veut dire « sept jours après l'heure réelle »,
 * pas « sept jours de plus qu'avant ». Un bouton relatif donnerait quatorze
 * jours à qui clique deux fois, et une série de sept jours testée à quatorze
 * n'est plus le même test.
 */
export async function setTestTimeAction(formData: FormData): Promise<void> {
  const parentId = String(formData.get('parent_id') ?? '');
  const days = Number(String(formData.get('days') ?? '0').replace(',', '.'));

  if (parentId.length === 0 || !Number.isFinite(days)) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);

  const { error } = await client.rpc('set_test_time_offset', {
    p_parent_id: parentId,
    p_offset_seconds: Math.trunc(days * SECONDS_PER_DAY),
  });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.simulation.timeSet`);
}

export async function resetTestFamilyAction(formData: FormData): Promise<void> {
  const parentId = String(formData.get('parent_id') ?? '');
  if (parentId.length === 0) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);

  const { error } = await client.rpc('reset_test_family', { p_parent_id: parentId });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.simulation.wasReset`);
}

/**
 * SUPPRIMER LE CONTENU DE DÉMONSTRATION.
 *
 * La fonction existait depuis la phase 0 et aucun écran ne l'appelait : elle
 * ne servait donc à rien. Sa place est ici, à côté des familles de test — les
 * deux gestes se font le même jour, juste avant d'ouvrir à de vraies familles.
 *
 * Elle ne touche que ce qui porte le drapeau `is_demo`. Rien de ce qu'Aïda a
 * écrit ne peut partir avec, et c'est la base qui le garantit.
 */
export async function deleteDemoContentAction(): Promise<void> {
  const { client } = await requireStaff(['admin']);

  const { data, error } = await client.rpc('delete_demo_content');

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  const counts = (data ?? {}) as {
    exercises?: number;
    texts?: number;
    lessons?: number;
    badges?: number;
  };

  // Les comptes passent par l'adresse, et c'est volontaire : « supprimé » sans
  // chiffre laisse croire que rien n'a bougé quand le contenu était déjà parti.
  const query = new URLSearchParams({
    ok: 'admin.simulation.demo.deleted',
    exercises: String(counts.exercises ?? 0),
    texts: String(counts.texts ?? 0),
    lessons: String(counts.lessons ?? 0),
    badges: String(counts.badges ?? 0),
  });

  redirect(`${PAGE}?${query.toString()}`);
}
