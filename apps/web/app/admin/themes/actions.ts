'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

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
 */

const LIST = '/admin/themes';
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

export async function createThemeAction(formData: FormData): Promise<void> {
  const slug = String(formData.get('slug') ?? '').trim();
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);

  if (!SLUG.test(slug)) redirect(`${LIST}?e=admin.error.slug`);
  if (label.length === 0) redirect(`${LIST}?e=admin.error.frRequired`);

  const { client } = await requireStaff();

  const { error } = await client.from('themes').insert({
    slug,
    label: { fr: label },
    ...(description.length > 0 ? { description: { fr: description } } : {}),
    sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
  });

  if (error) redirect(`${LIST}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}?ok=admin.created`);
}

export async function updateThemeAction(formData: FormData): Promise<void> {
  const slug = String(formData.get('slug') ?? '');
  const label = String(formData.get('label') ?? '').trim();
  const description = String(formData.get('description') ?? '').trim();
  const sortOrder = Number(formData.get('sort_order') ?? 0);
  const isActive = formData.get('is_active') === '1';

  if (label.length === 0) redirect(`${LIST}?e=admin.error.frRequired`);

  const { client } = await requireStaff();

  const { data: current } = await client
    .from('themes')
    .select('label, description')
    .eq('slug', slug)
    .maybeSingle();

  if (!current) redirect(`${LIST}?e=error.OL034`);

  const existingLabel = (current.label as Record<string, string> | null) ?? {};
  const existingDescription = (current.description as Record<string, string> | null) ?? {};

  const { error } = await client
    .from('themes')
    .update({
      label: { ...existingLabel, fr: label },
      description:
        description.length > 0
          ? { ...existingDescription, fr: description }
          : // Une description vide RETIRE le français plutôt que d'écrire une
            // chaîne vide : la cascade de repli doit voir un trou, pas un blanc.
            Object.fromEntries(
              Object.entries(existingDescription).filter(([lang]) => lang !== 'fr'),
            ),
      sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 0,
      is_active: isActive,
    })
    .eq('slug', slug);

  if (error) redirect(`${LIST}?e=${dbErrorKey(error)}`);

  redirect(`${LIST}?ok=admin.saved`);
}
