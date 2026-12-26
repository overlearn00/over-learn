'use server';

import { redirect } from 'next/navigation';
import { writeErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * OUVRIR OU FERMER UN NIVEAU SCOLAIRE.
 *
 * Un niveau ne se CRÉE pas et ne se SUPPRIME pas depuis l'interface, pour la
 * même raison qu'une matière : son code est une clé étrangère portée par les
 * textes, les leçons, les exercices et — surtout — par `children.level_code`.
 * En supprimer un ferait tomber des profils d'enfants. La seule écriture est
 * donc `is_active`, et le libellé reste celui du référentiel.
 *
 * AUCUNE GARDE DE RÔLE ICI, et c'est volontaire. Le droit d'écrire vient de la
 * politique `school_levels_write_staff` (admin et editor), pas d'un `if` dans
 * cette fonction : une règle écrite ici ne protégerait ni iOS, ni Android, ni
 * un appel direct à l'API. L'action écrit ; c'est la base qui refuse, et le
 * refus remonte traduit par `writeErrorKey`.
 *
 * Conséquence d'un refus RLS sur un UPDATE : zéro ligne touchée, sans erreur.
 * `writeErrorKey` exige donc l'identifiant de la ligne écrite — sans quoi un
 * `tutor` verrait « Enregistré » après un refus.
 */

const LIST = '/admin/niveaux';

export async function updateLevelAction(formData: FormData): Promise<void> {
  const code = String(formData.get('code') ?? '');
  const isActive = formData.get('is_active') === '1';

  const { client } = await requireStaff();

  const refusal = writeErrorKey(
    await client
      .from('school_levels')
      .update({ is_active: isActive })
      .eq('code', code)
      .select('code'),
  );
  if (refusal) redirect(`${LIST}?e=${refusal}`);

  redirect(`${LIST}?ok=admin.saved`);
}
