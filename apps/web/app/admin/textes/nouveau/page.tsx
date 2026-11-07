import Link from 'next/link';
import { AdminNav } from '@/components/admin-nav';
import { Shell } from '@/components/shell';
import { Card, Field, FormStatus, SelectField, Submit, TextArea } from '@/components/ui';
import { listAdminThemes, themeLabel } from '@/lib/admin';
import { createTextAction } from '@/app/admin/textes/actions';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getActiveLevels } from '@/lib/reference';
import { requireStaff } from '@/lib/staff';

/**
 * Création d'un texte de lecture. En brouillon, comme les exercices.
 *
 * Les thèmes proposés sont TOUS les thèmes, y compris ceux en brouillon : on
 * prépare souvent un texte et son thème en même temps. La base refusera
 * seulement de PUBLIER un texte dont le thème n'est pas publié, et l'écran de
 * modification le dira.
 */
export const dynamic = 'force-dynamic';

export default async function NewTextPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client, state } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [subjects, levels, themes] = await Promise.all([
    getActiveSubjects(client, locale),
    getActiveLevels(client, locale),
    listAdminThemes(client),
  ]);

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('admin.text.new.title')}</h1>
      <AdminNav t={t} />

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <Card>
        <form action={createTextAction} className="ol-stack">
          <input name="lang" type="hidden" value="fr" />
          <Field
            autoComplete="off"
            hint={t('admin.text.slug.hint')}
            label={t('admin.text.slug')}
            name="slug"
          />
          <SelectField
            label={t('admin.subject')}
            name="subject_code"
            options={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
          />
          <SelectField label={t('admin.level')} name="level_code" options={levels} />
          <SelectField
            label={t('admin.text.theme')}
            name="theme_slug"
            options={themes.map((theme) => ({
              value: theme.slug,
              label: themeLabel(theme, locale),
            }))}
          />
          <Field label={t('admin.text.heading')} name="heading" />
          <TextArea label={t('admin.text.body')} name="body" rows={10} />
          <Submit label={t('common.save')} variant="primary" />
        </form>
      </Card>

      <nav className="ol-row">
        <Link href="/admin/textes">{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
