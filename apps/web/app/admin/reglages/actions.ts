'use server';

import { redirect } from 'next/navigation';
import type { Json } from '@over-learn/db';
import { writeErrorKey } from '@/lib/errors';
import { listSettings, type SettingKind } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';
import { typedNumber } from '@/lib/typed-number';

/**
 * ÉCRITURE D'UN RÉGLAGE.
 *
 * Cette action ne connaît AUCUNE borne. Elle lit la nature du réglage dans la
 * base (`app_settings.editor`), convertit la saisie dans le bon type JSON, et
 * écrit. C'est le trigger `app_settings_validate` qui refuse une valeur hors
 * borne, et son refus remonte traduit.
 *
 * Recopier les bornes ici en ferait une deuxième source de vérité : le jour où
 * l'une bouge, l'écran refuserait une valeur que la base accepte, ou
 * l'inverse.
 */

const PAGE = '/admin/reglages';

/** La saisie, convertie selon la nature annoncée par la base, ou la clé du refus. */
function toJson(
  kind: SettingKind,
  formData: FormData,
  key: string,
): { value: NonNullable<Json> } | { refusal: string } {
  if (kind === 'bool') return { value: formData.get(`value_${key}`) === '1' };

  if (kind === 'int') {
    const typed = typedNumber(formData.get(`value_${key}`));
    return 'refusal' in typed ? typed : { value: Math.trunc(typed.value) };
  }

  if (kind === 'roles') {
    // `admin` est ajouté quoi qu'il arrive : la base l'exige, et une case
    // décochée par mégarde fermerait un droit que plus personne ne pourrait
    // rouvrir.
    const chosen = formData.getAll(`value_${key}`).map((value) => String(value));
    return { value: ['admin', ...chosen.filter((role) => role !== 'admin')] };
  }

  const text = String(formData.get(`value_${key}`) ?? '').trim();
  // Une adresse vide veut dire « ne rien afficher » : c'est une valeur.
  if (kind === 'email' || text.length > 0) return { value: text };
  return { refusal: 'common.required' };
}

export async function updateSettingAction(formData: FormData): Promise<void> {
  const key = String(formData.get('key') ?? '');
  if (key.length === 0) redirect(`${PAGE}?e=error.generic`);

  const { client } = await requireStaff(['admin']);

  // La nature du réglage vient de la base, pas du formulaire : un champ caché
  // trafiqué ne doit pas faire écrire un booléen là où un entier est attendu.
  const settings = await listSettings(client);
  const setting = settings.find((row) => row.key === key);

  if (!setting?.editor) redirect(`${PAGE}?e=error.OL034`);
  if (setting.editor.readonly) redirect(`${PAGE}?e=error.forbidden`);

  const typed = toJson(setting.editor.kind, formData, key);
  if ('refusal' in typed) redirect(`${PAGE}?e=${typed.refusal}`);

  const refusal = writeErrorKey(
    await client.from('app_settings').update({ value: typed.value }).eq('key', key).select('key'),
  );
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  redirect(`${PAGE}?ok=admin.saved`);
}
