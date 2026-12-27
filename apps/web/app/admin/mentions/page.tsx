import { formatDate } from '@over-learn/i18n';
import { createLegalVersionAction } from '@/app/admin/mentions/actions';
import { AdminShell } from '@/components/admin-shell';
import { LegalVersions } from '@/components/legal-versions';
import { Card, Field, SelectField, Submit, TextArea } from '@/components/ui';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { legalFingerprint } from '@/lib/legal-text';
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

      <LegalVersions
        labels={{
          heading: t('admin.text.heading'),
          body: t('admin.text.body'),
          save: t('common.save'),
          cancel: t('common.cancel'),
          publish: t('admin.legal.publish'),
          warning: t('admin.legal.publish.warning'),
        }}
        notice={noticeFrom(t, e, ok)}
        page="/admin/mentions"
        versions={documents.map((document) => {
          const type = t(`admin.legal.type.${document.docType}`);
          const text = {
            title: lineFor(document.title, 'fr'),
            body: lineFor(document.body, 'fr'),
          };
          return {
            id: document.id,
            type,
            version: document.version,
            state: document.publishedAt
              ? t('admin.legal.published', {
                  date: formatDate(new Date(document.publishedAt), locale),
                })
              : t('admin.legal.draft'),
            ...text,
            frozen: document.publishedAt ? t('admin.legal.published.frozen') : null,
            opened: legalFingerprint(text),
          };
        })}
      >
        <p className="ol-alert ol-alert--info">{t('admin.legal.intro')}</p>
        {documents.length === 0 ? <p className="ol-muted">{t('admin.legal.empty')}</p> : null}
      </LegalVersions>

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
