'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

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
 */

const LIST = '/admin/matieres';

/** Remplace une langue dans un champ traduisible, en gardant les autres. */
function merge(existing: unknown, value: string): Record<string, string> | null {
  const byLang = ((existing as Record<string, string> | null) ?? {}) as Record<string, string>;

  // Un libellé court vidé est RETIRÉ, pas écrit vide : l'écran doit retomber
  // sur le libellé complet, pas afficher un blanc.
  if (value.length === 0) {
    const rest = Object.fromEntries(Object.entries(byLang).filter(([code]) => code !== 'fr'));
    return Object.keys(rest).length > 0 ? rest : null;
  }
  return { ...byLang, fr: value };
}

export async function updateSubjectAction(formData: FormData): Promise<void> {
  const code = String(formData.get('code') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const shortLabel = String(formData.get('short_label') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);
  const isActive = formData.get('is_active') === '1';

  if (label.length === 0) redirect(`${LIST}?e=admin.error.frRequired`);

  const { client } = await requireStaff();

  const { data: current } = await client
    .from('subjects')
    .select('label, short_label')
    .eq('code', code)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  const { error } = await client
    .from('subjects')
    .update({
      label: merge(current.label, label) ?? { fr: label },
      short_label: merge(current.short_label, shortLabel),
      sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
      is_active: isActive,
    })
    .eq('code', code);

  if (error) redirect(`${LIST}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}?ok=admin.saved`);
}
