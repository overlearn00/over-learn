import Link from 'next/link';
import { AdminShell } from '@/components/admin-shell';
import { Card } from '@/components/ui';
import { TextForm } from '@/components/text-form';
import { listAdminThemes, themeLabel } from '@/lib/admin';
import { textFormLabels } from '@/lib/admin-labels';
import { getActiveSubjects } from '@/lib/content';
import { noticeFrom } from '@/lib/form-state';
import { getPage } from '@/lib/i18n';
import { getStaffLevels } from '@/lib/reference';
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
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  const [subjects, levels, themes] = await Promise.all([
    getActiveSubjects(client, locale),
    getStaffLevels(client, locale, t),
    listAdminThemes(client),
  ]);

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
      <h1>{t('admin.text.new.title')}</h1>

      <Card>
        <TextForm
          defaults={{
            slug: '',
            subjectCode: subjects[0]?.code ?? '',
            levelCode: levels[0]?.value ?? '',
            themeSlug: themes[0]?.slug ?? '',
            mediaId: null,
            heading: '',
            body: '',
            publishAt: '',
          }}
          labels={textFormLabels(t, state.timezone)}
          notice={noticeFrom(t, e, ok)}
          lang="fr"
          levels={levels}
          media={[]}
          mode="create"
          subjects={subjects.map((subject) => ({ value: subject.code, label: subject.label }))}
          themes={themes.map((theme) => ({ value: theme.slug, label: themeLabel(theme, locale) }))}
        />
      </Card>

      <nav className="ol-row">
        <Link href="/admin/textes">{t('common.back')}</Link>
      </nav>
    </AdminShell>
  );
}
