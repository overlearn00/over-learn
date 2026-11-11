import Link from 'next/link';
import { notFound } from 'next/navigation';
import { PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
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
import { EditorPreview, type PreviewField, type PreviewLabels } from '@/components/editor-preview';
import { getPage } from '@/lib/i18n';
import { listMedia, mediaAlt } from '@/lib/media';
import { requireStaff } from '@/lib/staff';

/** Modification d'un texte, une langue à la fois. */
export const dynamic = 'force-dynamic';

/**
 * Identifiant du motif de non-publication.
 *
 * Une seule valeur, parce qu'un écran de modification ne montre qu'un élément :
 * le bouton « Publier » grisé désigne la phrase déjà affichée plus haut, au
 * lieu de la répéter.
 */
const BLOCKED = 'publication-bloquee';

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

  const [blocker, settings, themes, media] = await Promise.all([
    publishBlocker(client, 'text', id),
    getWorkflowSettings(client),
    listAdminThemes(client),
    listMedia(client),
  ]);

  const heading = lineFor(text.title, lang);
  const body = lineFor(text.body, lang);
  const here = `/admin/textes/${id}`;
  const formId = 'texte';

  const previewFields: PreviewField[] = [
    { name: 'heading', as: 'title' },
    { name: 'body', as: 'body' },
  ];

  const previewLabels: PreviewLabels = {
    comfort: t('admin.preview.comfort'),
    width: t('admin.preview.width'),
    sizes: {
      small: t('reading.size.small'),
      medium: t('reading.size.medium'),
      large: t('reading.size.large'),
      xlarge: t('reading.size.xlarge'),
    },
  };

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="texts"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      narrow
      role={role}
      t={t}
    >
      <h1>{t('admin.text.edit.title')}</h1>
      <FormStatus errorKey={query.e} successKey={query.ok} t={t} />

      <Card>
        <h2>{textTitle(text, locale)}</h2>
        <StatusTag status={text.status} t={t} />
        <PublishState blocker={blocker} id={BLOCKED} t={t} />
        <StatusActions
          blocker={blocker}
          entity="text"
          id={id}
          reasonId={BLOCKED}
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
        <form action={updateTextAction} className="ol-stack" id={formId}>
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

          {/* L'image n'est pas un champ traduisible : une illustration ne
              change pas avec la langue, seul son texte de remplacement le
              fait — et celui-là se règle sur la fiche de l'image. */}
          {lang === 'fr' ? (
            <SelectField
              defaultValue={text.mediaId ?? ''}
              hint={t('admin.text.media.hint')}
              label={t('admin.text.media')}
              name="media_id"
              options={[
                { value: '', label: t('admin.text.media.none') },
                ...media.map((item) => ({
                  value: item.id,
                  label: mediaAlt(item, locale),
                })),
              ]}
              required={false}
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

      <Card>
        <h2>{t('admin.preview.title')}</h2>
        <p className="ol-muted">{t('admin.preview.intro')}</p>
        <EditorPreview fields={previewFields} formId={formId} labels={previewLabels} />
      </Card>

      <nav className="ol-row">
        <Link href="/admin/textes">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
