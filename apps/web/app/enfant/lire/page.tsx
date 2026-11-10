import Link from 'next/link';
import { redirect } from 'next/navigation';
import { ChildShell } from '@/components/child-shell';
import { Paywall } from '@/components/paywall';
import { ProgressBar } from '@/components/progress-bar';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getChildLibrary, resourceHref, type ResourceType } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';

/**
 * ONGLET « COURS » — la bibliothèque de l'élève.
 *
 * Textes thématiques ET leçons, dans une seule liste. Les maquettes montrent
 * les deux côte à côte (« Anglais · Texte thématique », « Maths · Leçon ») :
 * l'enfant cherche quelque chose à lire, pas un type de contenu.
 *
 * LA LISTE VIENT DE LA BASE (`child_library`), avec l'avancement déjà joint.
 * Deux requêtes côté web obligeraient à trier et fusionner dans l'écran, et
 * chaque client le ferait un peu différemment.
 *
 * Les filtres passent par l'URL et non par un état client : un filtre choisi
 * reste dans l'adresse, donc dans l'historique et dans un signet. C'est aussi
 * ce qui permet au parent de retrouver ce que son enfant lisait.
 */
export const dynamic = 'force-dynamic';

const FILTERS: readonly { key: string; type?: ResourceType; labelKey: string }[] = [
  { key: 'tout', labelKey: 'courses.filter.all' },
  { key: 'textes', type: 'text', labelKey: 'courses.filter.texts' },
  { key: 'lecons', type: 'lesson', labelKey: 'courses.filter.lessons' },
];

export default async function CoursesPage({
  searchParams,
}: {
  searchParams: Promise<{ type?: string; matiere?: string }>;
}) {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/lire'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  // Droit d'accès : la base tranche, l'écran se contente d'obéir. Afficher une
  // bibliothèque qu'on ne peut pas ouvrir serait une promesse en l'air.
  const { data: access } = await client.rpc('access_state');
  if ((access as { has_access?: boolean } | null)?.has_access === false) {
    return (
      <ChildShell t={t} tab="courses">
        <h1 className="ol-screen-title">{t('courses.title')}</h1>
        <Paywall t={t} />
      </ChildShell>
    );
  }

  const { type: typeParam, matiere } = await searchParams;
  const active = FILTERS.find((filter) => filter.key === typeParam) ?? FILTERS[0]!;

  const [subjects, entries] = await Promise.all([
    getActiveSubjects(client, locale),
    getChildLibrary(client, locale, child.id, {
      ...(active.type ? { type: active.type } : {}),
      ...(matiere ? { subjectCode: matiere } : {}),
    }),
  ]);

  const subjectLabel = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const keep = (next: Record<string, string | undefined>): string => {
    const query = new URLSearchParams();
    const merged = { type: typeParam, matiere, ...next };
    for (const [key, value] of Object.entries(merged)) {
      if (value) query.set(key, value);
    }
    const suffix = query.toString();
    return suffix ? `/enfant/lire?${suffix}` : '/enfant/lire';
  };

  return (
    <ChildShell t={t} tab="courses">
      <header className="ol-section">
        <h1 className="ol-screen-title">{t('courses.title')}</h1>
        <p className="ol-card-meta">{t('courses.intro')}</p>
      </header>

      {/*
        LES DEUX RANGÉES DE FILTRES SONT NOMMÉES, et leur sélection se voit.

        Deux défauts relevés à la revue de la phase D, et ils se tenaient : les
        deux rangées commençaient toutes les deux par « Tout », sans dire tout
        DE QUOI ; et la pastille choisie ne se distinguait pas des autres, parce
        qu'`aria-current` n'était lu que par les lecteurs d'écran. Un filtre
        qu'on ne voit pas appliqué donne une bibliothèque qui semble vide.

        Le nom de la rangée est maintenant écrit à côté d'elle, et il sert aussi
        de nom accessible au groupe : un seul texte, pas deux à tenir d'accord.
      */}
      <div className="ol-filter-row">
        <h2 className="ol-filter-row__label" id="filtre-type">
          {t('courses.filter.type')}
        </h2>
        <nav aria-labelledby="filtre-type" className="ol-chip-row">
          {FILTERS.map((filter) => (
            <Link
              className="ol-filter-chip"
              href={keep({ type: filter.key === 'tout' ? undefined : filter.key })}
              key={filter.key}
              {...(filter.key === active.key ? { 'aria-current': 'page' as const } : {})}
            >
              {t(filter.labelKey)}
            </Link>
          ))}
        </nav>
      </div>

      <div className="ol-filter-row">
        <h2 className="ol-filter-row__label" id="filtre-matiere">
          {t('courses.filter.subject')}
        </h2>
        <nav aria-labelledby="filtre-matiere" className="ol-chip-row">
          <Link
            className="ol-filter-chip"
            href={keep({ matiere: undefined })}
            {...(matiere ? {} : { 'aria-current': 'page' as const })}
          >
            {t('courses.filter.all')}
          </Link>
          {subjects.map((subject) => (
            <Link
              className="ol-filter-chip"
              href={keep({ matiere: subject.code })}
              key={subject.code}
              {...(matiere === subject.code ? { 'aria-current': 'page' as const } : {})}
            >
              {subject.shortLabel}
            </Link>
          ))}
        </nav>
      </div>

      {entries.length === 0 ? (
        <p className="ol-card-meta">{t('courses.empty')}</p>
      ) : (
        <ul className="ol-list">
          {entries.map((entry) => (
            <li key={`${entry.type}-${entry.id}`}>
              <Link
                className="ol-resource-card"
                href={resourceHref(entry.type, entry.slug, entry.lastPage)}
              >
                <h2 className="ol-resource-card__title">{entry.title}</h2>
                <span className="ol-card-meta">
                  {t('resource.meta', {
                    subject: subjectLabel.get(entry.subjectCode) ?? '',
                    type: t(`resource.type.${entry.type}`),
                  })}
                </span>
                {entry.summary ? <span className="ol-card-meta">{entry.summary}</span> : null}
                <ProgressBar
                  completed={entry.completed}
                  read={entry.pagesRead}
                  t={t}
                  total={entry.pagesTotal}
                />
              </Link>
            </li>
          ))}
        </ul>
      )}
    </ChildShell>
  );
}
