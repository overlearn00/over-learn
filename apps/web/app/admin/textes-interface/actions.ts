'use server';

import { redirect } from 'next/navigation';
import { writeErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * ÉCRITURE D'UN TEXTE D'INTERFACE.
 *
 * C'est la table la plus exposée du produit : chaque mot affiché vient d'ici.
 * Deux précautions, et une seule est dans ce fichier.
 *
 * Ici : un texte vide est refusé. La base le refuserait aussi
 * (`ui_strings_value_not_blank`), mais un message clair vaut mieux qu'une
 * contrainte violée — et surtout, un libellé vide ne se voit pas : le bouton
 * existerait, muet.
 *
 * En base : le rôle autorisé (`ui_strings_edit_roles`, OL036) et l'historique.
 * Si cette action disparaissait, les deux tiendraient encore.
 */

const LIST = '/admin/textes-interface';

function back(lang: string, needle: string, key?: string): string {
  const query = new URLSearchParams({ lang, ...(needle ? { q: needle } : {}) });
  const path = key ? `${LIST}/${encodeURIComponent(key)}` : LIST;
  return `${path}?${query.toString()}`;
}

export async function updateUiStringAction(formData: FormData): Promise<void> {
  const key = String(formData.get('key') ?? '');
  const lang = String(formData.get('lang') ?? 'fr');
  const needle = String(formData.get('q') ?? '');
  const value = String(formData.get('value') ?? '').trim();

  const target = back(lang, needle, key);

  if (key.length === 0) redirect(`${LIST}?e=error.generic`);
  if (value.length === 0) redirect(`${target}&e=admin.error.frRequired`);

  const { client } = await requireStaff();

  // `upsert` et non `update` : traduire une clé qui n'existe pas encore dans
  // cette langue est le cas le plus courant de cet écran.
  const refusal = writeErrorKey(
    await client
      .from('ui_strings')
      .upsert({ key, lang, value }, { onConflict: 'key,lang' })
      .select('key'),
  );
  if (refusal) redirect(`${target}&e=${refusal}`);

  redirect(`${target}&ok=admin.saved`);
}
