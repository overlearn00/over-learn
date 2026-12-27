'use server';

import { redirect } from 'next/navigation';
import { dbErrorKey, rpcErrorKey, writeErrorKey } from '@/lib/errors';
import { refused, typedFields, type FormState } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { legalFingerprint, legalPublishRefusal } from '@/lib/legal-text';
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

/**
 * UN BROUILLON : l'enregistrer, ou le publier.
 *
 * Un seul formulaire, donc une seule action : publier doit voir ce qui est TAPÉ
 * pour refuser un texte pas enregistré. C'est la version enregistrée qui part en
 * ligne, et personne ne la rappelle. Un refus rend la saisie.
 */
export async function editLegalVersionAction(
  previous: FormState,
  formData: FormData,
): Promise<FormState> {
  const id = String(formData.get('id') ?? '');
  const title = String(formData.get('title') ?? '').trim();
  const body = String(formData.get('body') ?? '').trim();

  const { client, state } = await requireStaff(['admin']);
  const { t } = await getPage(client, state.locale);
  const kept = typedFields(formData);
  const refuse = (key: string, values = kept) => refused(previous, t(key), values);

  const { data: current } = await client
    .from('legal_documents')
    .select('title, body')
    .eq('id', id)
    .maybeSingle();

  if (!current) return refuse('error.OL034');

  const savedTitle = (current.title as Record<string, string> | null) ?? {};
  const savedBody = (current.body as Record<string, string> | null) ?? {};

  if (formData.get('intent') === 'publish') {
    const saved = { title: savedTitle.fr ?? '', body: savedBody.fr ?? '' };
    const opened = String(formData.get('opened') ?? '');
    const reason = legalPublishRefusal({ title, body }, opened, saved);

    // Changée ailleurs : le nouveau texte se montre, c'est lui qu'il faut relire.
    // Rien ne se perd, la saisie était celle de l'ouverture.
    if (reason === 'admin.legal.publish.changed') {
      return refuse(reason, { id, ...saved, opened: legalFingerprint(saved) });
    }
    if (reason) return refuse(reason);

    const { error } = await client.rpc('publish_legal_document', { p_id: id });
    if (error) return refuse(rpcErrorKey(error));

    redirect(`${PAGE}?ok=admin.statusChanged`);
  }

  if (title.length === 0 || body.length === 0) return refuse('admin.error.frRequired');

  // Sur une version publiée, la base refuse (OL037) et le message l'explique.
  const refusal = writeErrorKey(
    await client
      .from('legal_documents')
      .update({ title: { ...savedTitle, fr: title }, body: { ...savedBody, fr: body } })
      .eq('id', id)
      .select('id'),
  );
  if (refusal) return refuse(refusal);

  redirect(`${PAGE}?ok=admin.saved`);
}
