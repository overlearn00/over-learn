'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, rpcErrorKey, writeErrorKey } from '@/lib/errors';
import { requireStaff } from '@/lib/staff';

/**
 * VERSIONS DES TEXTES LÉGAUX.
 *
 * Un consentement enregistre la VERSION acceptée, pas le texte. Deux
 * conséquences, toutes deux tenues par la base :
 *
 *   - une version publiée est FIGÉE (OL037). Corriger veut dire publier une
 *     nouvelle version ;
 *   - publier est IRRÉVERSIBLE : des consentements désigneront cette version,
 *     et la dépublier les viderait de sens.
 *
 * Réservé à l'administration : un éditeur corrige des exercices, il n'engage
 * pas l'entreprise.
 */

const PAGE = '/admin/mentions';
const VERSION = /^[a-z0-9]+(?:-[a-z0-9]+)*$/u;

export async function createLegalVersionAction(formData: FormData): Promise<void> {
  const docType = String(formData.get('doc_type') ?? '');
  const version = String(formData.get('version') ?? '').trim();
  const title = String(formData.get('title') ?? '').trim();
  const body = String(formData.get('body') ?? '').trim();

  if (docType !== 'terms' && docType !== 'privacy') redirect(`${PAGE}?e=error.generic`);
  if (!VERSION.test(version)) redirect(`${PAGE}?e=admin.error.slug`);
  if (title.length === 0 || body.length === 0) redirect(`${PAGE}?e=admin.error.frRequired`);

  const { client } = await requireStaff(['admin']);

  // Créée NON publiée : relire avant d'engager l'entreprise est la seule
  // raison d'avoir deux étapes.
  const { error } = await client.from('legal_documents').insert({
    doc_type: docType,
    version,
    title: { fr: title },
    body: { fr: body },
  });

  if (error) redirect(`${PAGE}?e=${dbErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.created`);
}

export async function updateLegalVersionAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');
  const title = String(formData.get('title') ?? '').trim();
  const body = String(formData.get('body') ?? '').trim();

  if (title.length === 0 || body.length === 0) redirect(`${PAGE}?e=admin.error.frRequired`);

  const { client } = await requireStaff(['admin']);

  const { data: current } = await client
    .from('legal_documents')
    .select('title, body')
    .eq('id', id)
    .maybeSingle();

  if (!current) redirect(`${PAGE}?e=error.OL034`);

  const existingTitle = (current.title as Record<string, string> | null) ?? {};
  const existingBody = (current.body as Record<string, string> | null) ?? {};

  // Sur une version publiée, la base refuse (OL037) et le message l'explique.
  const refusal = writeErrorKey(
    await client
      .from('legal_documents')
      .update({
        title: { ...existingTitle, fr: title },
        body: { ...existingBody, fr: body },
      })
      .eq('id', id)
      .select('id'),
  );
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  redirect(`${PAGE}?ok=admin.saved`);
}

export async function publishLegalVersionAction(formData: FormData): Promise<void> {
  const id = String(formData.get('id') ?? '');

  const { client } = await requireStaff(['admin']);
  const { error } = await client.rpc('publish_legal_document', { p_id: id });

  if (error) redirect(`${PAGE}?e=${rpcErrorKey(error)}`);

  redirect(`${PAGE}?ok=admin.statusChanged`);
}
