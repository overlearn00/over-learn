'use server';

import { redirect } from 'next/navigation';
import { writeErrorKey } from '@/lib/errors';
import { refused, typedFields, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';
import { mergeLanguages } from '@/lib/translatable';

/**
 * ÉCRITURE D'UNE MATIÈRE.
 *
 * Une matière ne se CRÉE pas et ne se SUPPRIME pas depuis l'interface, et c'est
 * volontaire : son code est une clé étrangère portée par les textes, les
 * leçons, les exercices et les tentatives. En ajouter une veut dire décider de
 * son contenu, de son niveau et de ses exercices — c'est une décision de
 * produit, pas un clic. Et en supprimer une ferait tomber tout ce qui s'y
 * rattache.
 *
 * Ce que cet écran règle : les deux libellés, l'ordre d'affichage, et le fait
 * qu'elle soit proposée aux élèves. Retirer une matière du produit, c'est la
 * décocher.
 *
 * Un refus répond, il ne redirige pas : la saisie revient dans le formulaire
 * (voir lib/form-state.ts).
 */

const LIST = '/admin/matieres';

export async function updateSubjectAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const code = String(formData.get('code') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const shortLabel = String(formData.get('short_label') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);
  const isActive = formData.get('is_active') === '1';

  const { client, state } = await requireStaff();
  const { t } = await getPage(client, state.locale);
  const no = (key: string): FormState =>
    refused(previous, t(key), typedFields(formData, ['is_active']));

  if (label.length === 0) return no('admin.error.frRequired');

  const { data: current } = await client
    .from('subjects')
    .select('label, short_label')
    .eq('code', code)
    .maybeSingle();

  if (!current) return no('error.OL034');

  const refusal = writeErrorKey(
    await client
      .from('subjects')
      .update({
        label: mergeLanguages(current.label, { fr: label }) ?? { fr: label },
        // Vidé, le champ ENTIER vaut `null` : l'écran retombe sur le libellé
        // complet. Une traduction restée seule serait refusée par la base.
        short_label: mergeLanguages(current.short_label, { fr: shortLabel }),
        sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
        is_active: isActive,
      })
      .eq('code', code)
      .select('code'),
  );
  if (refusal) return no(refusal);

  redirect(`${LIST}?ok=admin.saved`);
}
