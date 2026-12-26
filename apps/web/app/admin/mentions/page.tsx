import { formatDate } from '@over-learn/i18n';
import {
  createLegalVersionAction,
  publishLegalVersionAction,
  updateLegalVersionAction,
} from '@/app/admin/mentions/actions';
import { AdminShell } from '@/components/admin-shell';
import { Card, Field, FormStatus, SelectField, Submit, TextArea } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listLegalDocuments } from '@/lib/pilotage';
import { requireStaff } from '@/lib/staff';

/**
 * Conditions d'utilisation et politique de confidentialité.
 *
 * Deux étapes séparées — écrire, puis publier — et ce n'est pas une
 * cérémonie : publier est irréversible, parce que des consentements
 * désigneront cette version. L'avertissement est à côté du bouton, pas dans
 * une note de bas de page.
 */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function AdminLegalPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state, role } = await requireStaff(['admin']);
  const { locale, t } = await getPage(client, state.locale);

  const documents = await listLegalDocuments(client);

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="legal"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.legal.title')}</h1>
      <FormStatus errorKey={e} successKey={ok} t={t} />

      <p className="ol-alert ol-alert--info">{t('admin.legal.intro')}</p>

      {documents.length === 0 ? <p className="ol-muted">{t('admin.legal.empty')}</p> : null}

      {documents.map((document) => (
        <Card key={document.id}>
          <h2>{t(`admin.legal.type.${document.docType}`)}</h2>
          <p className="ol-hint">{document.version}</p>
          <p className="ol-muted">
            {document.publishedAt
              ? t('admin.legal.published', {
                  date: formatDate(new Date(document.publishedAt), locale),
                })
              : t('admin.legal.draft')}
          </p>

          {document.publishedAt ? (
            <>
              <p className="ol-alert ol-alert--info">{t('admin.legal.published.frozen')}</p>
              <p className="ol-prose">{lineFor(document.title, 'fr')}</p>
            </>
          ) : (
            <>
              <form action={updateLegalVersionAction} className="ol-stack ol-stack--tight">
                <input name="id" type="hidden" value={document.id} />
                {/* Un brouillon et le formulaire du bas portent les mêmes champs :
                    sans `id` propre, une étiquette désignait celui de l'autre. */}
                <Field
                  defaultValue={lineFor(document.title, 'fr')}
                  id={`title-${document.id}`}
                  label={t('admin.text.heading')}
                  name="title"
                />
                <TextArea
                  defaultValue={lineFor(document.body, 'fr')}
                  id={`body-${document.id}`}
                  label={t('admin.text.body')}
                  name="body"
                  rows={14}
                />
                <Submit label={t('common.save')} />
              </form>

              <p className="ol-alert ol-alert--error">{t('admin.legal.publish.warning')}</p>
              <form action={publishLegalVersionAction}>
                <input name="id" type="hidden" value={document.id} />
                <Submit label={t('admin.legal.publish')} variant="danger" />
              </form>
            </>
          )}
        </Card>
      ))}

      <Card>
        <h2>{t('admin.legal.new')}</h2>
        <form action={createLegalVersionAction} className="ol-stack ol-stack--tight">
          <SelectField
            label={t('admin.strings.key')}
            name="doc_type"
            options={[
              { value: 'terms', label: t('admin.legal.type.terms') },
              { value: 'privacy', label: t('admin.legal.type.privacy') },
            ]}
          />
          <Field
            autoComplete="off"
            hint={t('admin.legal.version.hint')}
            label={t('admin.legal.version')}
            name="version"
          />
          <Field label={t('admin.text.heading')} name="title" />
          <TextArea label={t('admin.text.body')} name="body" rows={10} />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>
    </AdminShell>
  );
}
