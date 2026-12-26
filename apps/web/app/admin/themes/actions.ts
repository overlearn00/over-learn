'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, typedFields, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';
import { mergeLanguages } from '@/lib/translatable';

/**
 * ÉCRITURE DES THÈMES.
 *
 * Le thème est le levier de motivation du produit : un enfant lit sur le sport
 * ou la cuisine parce que cela l'intéresse. La liste livrée en phase 2a est
 * PROVISOIRE, et c'est tout l'objet de cet écran — la vraie liste viendra
 * d'Aïda, et elle ne doit pas attendre une migration.
 *
 * Un thème se modifie mais ne se supprime pas depuis l'interface : des textes
 * y sont rattachés par clé étrangère, et une suppression ferait tomber le
 * texte avec lui. Pour retirer un thème, on le décoche (« proposé aux
 * enfants ») ou on l'archive.
 *
 * Un refus répond, il ne redirige pas : la saisie revient dans le formulaire
 * (voir lib/form-state.ts).
 */

const LIST = '/admin/themes';
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

export async function createThemeAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const slug = String(formData.get('slug') ?? '').trim();
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);

  const { client, state } = await requireStaff();
  const { t } = await getPage(client, state.locale);
  const no = (key: string): FormState => refused(previous, t(key), typedFields(formData));

  if (!SLUG.test(slug)) return no('admin.error.slug');
  if (label.length === 0) return no('admin.error.frRequired');

  const { error } = await client.from('themes').insert({
    slug,
    label: { fr: label },
    ...(description.length > 0 ? { description: { fr: description } } : {}),
    sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
  });

  if (error) return no(dbErrorKey(error));

  redirect(`${LIST}?ok=admin.created`);
}

export async function updateThemeAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const slug = String(formData.get('slug') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);
  const isActive = formData.get('is_active') === '1';

  const { client, state } = await requireStaff();
  const { t } = await getPage(client, state.locale);
  const no = (key: string): FormState =>
    refused(previous, t(key), typedFields(formData, ['is_active']));

  if (label.length === 0) return no('admin.error.frRequired');

  const { data: current } = await client
    .from('themes')
    .select('label, description')
    .eq('slug', slug)
    .maybeSingle();

  if (!current) return no('error.OL034');

  const refusal = writeErrorKey(
    await client
      .from('themes')
      .update({
        label: mergeLanguages(current.label, { fr: label }) ?? { fr: label },
        // Vidée, la description ENTIÈRE vaut `null` : une traduction restée
        // seule serait refusée par la base.
        description: mergeLanguages(current.description, { fr: description }),
        sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
        is_active: isActive,
      })
      .eq('slug', slug)
      .select('slug'),
  );
  if (refusal) return no(refusal);

  redirect(`${LIST}?ok=admin.saved`);
}
