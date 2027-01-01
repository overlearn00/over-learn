'use server';

import { redirect } from 'next/navigation';
import { outcomePath } from '@/lib/admin-outcome';
import { rpcErrorKey } from '@/lib/errors';
import { SECONDS_PER_DAY } from '@/lib/simulation';
import { requireStaff } from '@/lib/staff';
import { settleCancellationsQuietly } from '@/lib/subscription';
import { createTestFamily, MAX_TEST_CHILDREN, type TestChild } from '@/lib/test-family';
import { typedNumber } from '@/lib/typed-number';

/**
 * LES GESTES DE LA SIMULATION, depuis la page du site.
 *
 * Créer une famille de test exige la clé de service : la règle et ses
 * précautions vivent dans `lib/test-family.ts`, que les applications emploient
 * aussi. Les autres gestes n'emploient que la session de l'administrateur.
 */

const PAGE = '/admin/simulation';

function readChildren(formData: FormData): TestChild[] {
  const children: TestChild[] = [];

  for (let index = 1; index <= MAX_TEST_CHILDREN; index += 1) {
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
  const outcome = await createTestFamily(client, { displayName, email, password, pin, children });
  redirect(outcomePath(PAGE, outcome));
}

/**
 * Déplacer l'heure d'un compte de test.
 *
 * Le décalage est ABSOLU : « 7 » veut dire « sept jours après l'heure réelle »,
 * pas « sept jours de plus qu'avant ». Un bouton relatif donnerait quatorze
 * jours à qui clique deux fois, et une série de sept jours testée à quatorze
 * n'est plus le même test.
 *
 * Un champ vidé est refusé : revenir à l'heure réelle a son propre bouton.
 */
export async function setTestTimeAction(formData: FormData): Promise<void> {
  const parentId = String(formData.get('parent_id') ?? '');
  if (parentId.length === 0) redirect(`${PAGE}?e=error.generic`);

  const days = typedNumber(formData.get('days'));
  if ('refusal' in days) redirect(`${PAGE}?e=${days.refusal}`);

  const { client } = await requireStaff(['admin']);

  const { error } = await client.rpc('set_test_time_offset', {
    p_parent_id: parentId,
    p_offset_seconds: Math.trunc(days.value * SECONDS_PER_DAY),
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

  // Son abonnement de test s'arrête aussi chez Stripe.
  await settleCancellationsQuietly();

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
