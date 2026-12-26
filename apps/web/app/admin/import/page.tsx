import Link from 'next/link';
import { ImportPanel, type ImportLabels } from '@/components/import-panel';
import { AdminShell } from '@/components/admin-shell';
import { Card, FormStatus } from '@/components/ui';
import { publicEnv } from '@/lib/env';
import { getPage } from '@/lib/i18n';
import { requireStaff } from '@/lib/staff';

/**
 * IMPORT ET EXPORT EN MASSE.
 *
 * Saisir deux cents exercices un par un dans un formulaire n'est pas un
 * travail. Aïda prépare son contenu dans un tableur, et l'administration doit
 * savoir recevoir un tableau.
 *
 * Tout ce qui est importé entre en BROUILLON, sans exception. Importer n'est
 * pas publier : deux cents lignes mises en ligne d'un coup sans relecture
 * seraient le contraire de ce que la phase 3a a mis en place.
 */
export const dynamic = 'force-dynamic';

export default async function AdminImportPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; laisses?: string; format?: string }>;
}) {
  const { e, ok, laisses, format } = await searchParams;
  const { client, state, role } = await requireStaff();
  const { locale, t } = await getPage(client, state.locale);

  // L'export des exercices attend une confirmation : il en laisse de côté.
  const leftOut = /^[1-9]\d{0,5}$/u.test(laisses ?? '') ? laisses : undefined;

  // La clé publiable est publique par construction : c'est la RLS qui protège
  // les données. Elle est passée au composant client plutôt que lue par lui.
  const supabase = {
    url: publicEnv.supabaseUrl(),
    key: publicEnv.supabasePublishableKey(),
  };

  const importLabels: ImportLabels = {
    file: t('admin.import.file'),
    fileHint: t('admin.import.file.hint'),
    empty: t('admin.import.empty'),
    badEncoding: t('admin.import.badEncoding'),
    report: t('admin.import.report'),
    line: t('admin.import.line'),
    confirm: t('admin.import.confirm'),
    done: t('admin.import.done'),
    update: t('admin.import.update'),
    updateHint: t('admin.import.update.hint'),
    updatedDetail: t('admin.import.updated'),
    publishedWarning: t('admin.import.publishedWarning'),
  };

  return (
    <AdminShell
      accountName={state.display_name}
      client={client}
      current="import"
      hasMfa={state.has_mfa_factor}
      locale={locale}
      role={role}
      t={t}
    >
      <h1>{t('admin.import.title')}</h1>
      <FormStatus
        errorKey={e}
        infoKey={leftOut ? 'admin.export.tooManyChoices' : undefined}
        successKey={ok}
        t={t}
        vars={leftOut ? { count: leftOut } : undefined}
      />
      {leftOut ? (
        <p className="ol-row">
          <Link
            className="ol-button"
            href={`/admin/export/exercise?confirme=1${format === 'xlsx' ? '&format=xlsx' : ''}`}
            prefetch={false}
          >
            {t('admin.export.withoutThem')}
          </Link>
        </p>
      ) : null}

      <p className="ol-muted">{t('admin.import.intro')}</p>
      <p className="ol-alert ol-alert--info">{t('admin.import.draftOnly')}</p>

      <Card>
        <h2>{t('admin.import.templates')}</h2>
        <p className="ol-muted">{t('admin.import.templates.intro')}</p>
        <nav className="ol-row">
          <Link className="ol-button" href="/admin/import/modele/text">
            {t('admin.import.template.text')}
          </Link>
          <Link className="ol-button" href="/admin/import/modele/exercise">
            {t('admin.import.template.exercise')}
          </Link>
          <Link className="ol-button" href="/admin/import/modele/lesson">
            {t('admin.import.template.lesson')}
          </Link>
        </nav>
      </Card>

      <Card>
        <h2>{t('admin.texts.title')}</h2>
        <ImportPanel kind="text" labels={importLabels} locale={locale} supabase={supabase} />
      </Card>

      <Card>
        <h2>{t('admin.exercises.title')}</h2>
        <ImportPanel kind="exercise" labels={importLabels} locale={locale} supabase={supabase} />
      </Card>

      <Card>
        <h2>{t('admin.lessons.title')}</h2>
        {/* La règle « une ligne par section » est dite ICI et non seulement dans
            le modèle : c'est la seule chose qui surprend dans cet import. */}
        <p className="ol-muted">{t('admin.import.lesson.hint')}</p>
        <ImportPanel kind="lesson" labels={importLabels} locale={locale} supabase={supabase} />
      </Card>

      <Card>
        <h2>{t('admin.export.title')}</h2>
        <p className="ol-muted">{t('admin.export.intro')}</p>
        <p className="ol-hint">{t('admin.export.answerColumn')}</p>
        {/* DEUX FORMATS, ET LE CHOIX EST DIT AVANT LE CLIC (lot N1).
            Le classeur s'ouvre sans rien demander ; le CSV est celui qui se
            réimporte. Un seul bouton par famille obligerait Aïda à savoir
            laquelle des deux choses elle fait — et le jour où elle se trompe,
            c'est une demi-journée perdue à réparer des accents. */}
        <p className="ol-muted">{t('admin.export.formats')}</p>
        <nav className="ol-row">
          <Link className="ol-button" href="/admin/export/text?format=xlsx">
            {t('admin.export.xlsx.text')}
          </Link>
          <Link className="ol-button" href="/admin/export/exercise?format=xlsx">
            {t('admin.export.xlsx.exercise')}
          </Link>
          <Link className="ol-button" href="/admin/export/lesson?format=xlsx">
            {t('admin.export.xlsx.lesson')}
          </Link>
        </nav>
        <nav className="ol-row">
          <Link className="ol-button" href="/admin/export/text">
            {t('admin.export.text')}
          </Link>
          <Link className="ol-button" href="/admin/export/exercise">
            {t('admin.export.exercise')}
          </Link>
          {/* Les leçons avaient un modèle d'import et pas de bouton d'export :
              l'adresse existait, sans lien pour y mener (recette du
              11 novembre 2026, n° 6). */}
          <Link className="ol-button" href="/admin/export/lesson">
            {t('admin.export.lesson')}
          </Link>
        </nav>
      </Card>
    </AdminShell>
  );
}
