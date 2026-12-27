import Link from 'next/link';
import { notFound } from 'next/navigation';
import { DeleteAction, PublishState, StatusActions, StatusTag } from '@/components/admin-nav';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import { TextForm } from '@/components/text-form';
import {
  allowedTransitions,
  deleteBlocker,
  EDIT_LANGS,
  getAdminText,
  getWorkflowSettings,
  isEditLang,
  listAdminThemes,
  publishBlocker,
  textTitle,
  themeLabel,
} from '@/lib/admin';
import { textFormLabels } from '@/lib/admin-labels';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { toLocalInput } from '@/lib/publish-at';
import { getStaffLevels, getStaffSubjects, subjectChoices } from '@/lib/reference';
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

  const [blocker, removable, settings, themes, media, subjects, levels] = await Promise.all([
    publishBlocker(client, 'text', id),
    deleteBlocker(client, 'text', id),
    getWorkflowSettings(client),
    listAdminThemes(client),
    listMedia(client),
    getStaffSubjects(client, locale),
    getStaffLevels(client, locale, t),
  ]);

  const heading = lineFor(text.title, lang);
  const body = lineFor(text.body, lang);
  const here = `/admin/textes/${id}`;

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
        <DeleteAction
          blocker={removable}
          entity="text"
          id={id}
          next="/admin/textes"
          t={t}
          target={textTitle(text, locale)}
        />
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
        <TextForm
          canChangeSlug={text.status === 'draft'}
          defaults={{
            id,
            slug: text.slug,
            subjectCode: text.subjectCode,
            levelCode: text.levelCode,
            themeSlug: text.themeSlug,
            mediaId: text.mediaId,
            heading,
            body,
            publishAt: toLocalInput(text.publishAt, state.timezone),
          }}
          labels={textFormLabels(t, state.timezone)}
          notice={noticeFrom(t, query.e, query.ok)}
          lang={lang}
          levels={levels}
          media={media.map((item) => ({ value: item.id, label: mediaAlt(item, locale) }))}
          mode="update"
          subjects={subjectChoices(subjects, text.subjectCode)}
          themes={themes.map((theme) => ({ value: theme.slug, label: themeLabel(theme, locale) }))}
        />
      </Card>

      <nav className="ol-row">
        <Link href="/admin/textes">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
