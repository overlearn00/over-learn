import Link from 'next/link';
import { notFound } from 'next/navigation';
import { AdminNav, PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { Shell } from '@/components/shell';
import { Card, Field, FormStatus, SelectField, Submit, TextArea } from '@/components/ui';
import {
  allowedTransitions,
  EDIT_LANGS,
  getAdminText,
  getWorkflowSettings,
  isEditLang,
  listAdminThemes,
  publishBlocker,
  textTitle,
  themeLabel,
} from '@/lib/admin';
import { updateTextAction } from '@/app/admin/textes/actions';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/** Modification d'un texte, une langue à la fois. */
export const dynamic = 'force-dynamic';

function lineFor(value: unknown, lang: string): string {
  const byLang = value as Record<string, string> | null;
  return byLang?.[lang] ?? '';
}

export default async function EditTextPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ lang?: string; e?: string; ok?: string }>;
}) {
  const { id } = await params;
  const query = await searchParams;
  const lang = isEditLang(query.lang) ? query.lang : 'fr';

  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const text = await getAdminText(client, id);
  if (!text) notFound();

  const [blocker, settings, themes] = await Promise.all([
    publishBlocker(client, 'text', id),
    getWorkflowSettings(client),
    listAdminThemes(client),
  ]);

  const heading = lineFor(text.title, lang);
  const body = lineFor(text.body, lang);
  const here = `/admin/textes/${id}`;

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('admin.text.edit.title')}</h1>
      <AdminNav t={t} />

      <FormStatus errorKey={query.e} successKey={query.ok} t={t} />

      <Card>
        <h2>{textTitle(text, locale)}</h2>
        <StatusTag status={text.status} t={t} />
        <PublishState blocker={blocker} t={t} />
        <StatusActions
          entity="text"
          id={id}
          next={here}
          status={text.status}
          t={t}
          transitions={allowedTransitions(text.status, role, settings)}
        />
        <nav className="ol-row">
          <Link href={`${here}/historique`}>{t('admin.action.history')}</Link>
        </nav>
      </Card>

      <Card>
        <h2>{t('admin.lang.legend')}</h2>
        <nav className="ol-row">
          {EDIT_LANGS.map((code) => (
            <Link href={`${here}?lang=${code}`} key={code}>
              {t(`admin.lang.${code}`)}
            </Link>
          ))}
        </nav>
        {heading.length === 0 && body.length === 0 ? (
          <p className="ol-alert ol-alert--info">{t('admin.lang.missing')}</p>
        ) : null}
      </Card>

      <Card>
        <form action={updateTextAction} className="ol-stack">
          <input name="id" type="hidden" value={id} />
          <input name="lang" type="hidden" value={lang} />

          {/* Le thème ne se règle qu'en français : il n'est pas traduisible,
              c'est une clé de référentiel. */}
          {lang === 'fr' ? (
            <SelectField
              defaultValue={text.themeSlug}
              label={t('admin.text.theme')}
              name="theme_slug"
              options={themes.map((theme) => ({
                value: theme.slug,
                label: themeLabel(theme, locale),
              }))}
            />
          ) : null}

          <Field
            defaultValue={heading}
            label={t('admin.text.heading')}
            name="heading"
            required={lang === 'fr'}
          />
          <TextArea
            defaultValue={body}
            label={t('admin.text.body')}
            name="body"
            required={lang === 'fr'}
            rows={12}
          />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>

      <nav className="ol-row">
        <Link href="/admin/textes">{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
