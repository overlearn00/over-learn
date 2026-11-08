import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Avatar } from '@/components/avatar';
import { ChildShell } from '@/components/child-shell';
import { ProgressBar } from '@/components/progress-bar';
import { Submit } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import {
  getAvatarState,
  getChildStreak,
  getDailyExercise,
  getResumeReading,
} from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  isParentUnlocked,
  requireOnboardedParent,
} from '@/lib/session';
import { leaveChildModeAction } from '@/app/auth/actions';
import { startSessionAction } from '@/app/enfant/entrainement/actions';

/**
 * ACCUEIL DE L'ÉLÈVE — la maquette d'Aïda, écran 1.
 *
 * De haut en bas : la salutation et la série, la carte de l'avatar avec sa
 * bulle, l'exercice du jour, les trois matières, les ressources à reprendre.
 * La barre d'onglets est posée par `ChildShell`.
 *
 * TOUT CE QUI EST CALCULÉ VIENT DE LA BASE. L'exercice du jour, la série en
 * cours, les ressources à reprendre : trois fonctions SQL, trois règles qui
 * s'appliqueront à iOS et Android sans être réécrites. Cette page choisit un
 * ordre d'affichage, et rien d'autre.
 *
 * UNE SEULE COULEUR D'ACCENT : le corail n'habille que « Commencer ». Les
 * matières sont au contour, les ressources sur fond crème. C'est la règle de la
 * charte, et c'est aussi ce qui fait que l'enfant sait où aller.
 *
 * Le prénom affiché ne vient PAS du cookie (qui ne contient qu'un
 * identifiant), mais d'une lecture en base soumise à la RLS. Conséquence utile :
 * un identifiant d'enfant d'une autre famille écrit à la main dans le cookie ne
 * rend rien du tout, et on retombe sur « qui joue ? ».
 */
export const dynamic = 'force-dynamic';

export default async function ChildHomePage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  // Le mode enfant et l'espace parent ne sont jamais ouverts en même temps.
  // Une page ne peut pas écrire de cookie pendant son rendu : elle constate, et
  // délègue la fermeture au gestionnaire de route, qui revient ici.
  if (await isParentUnlocked(userId)) redirect(childEntryPath('/enfant'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const [subjects, streak, daily, resume, avatar] = await Promise.all([
    getActiveSubjects(client, locale),
    getChildStreak(client, child.id),
    getDailyExercise(client, child.id),
    getResumeReading(client, locale, child.id),
    getAvatarState(client, child.id),
  ]);

  const subjectLabel = new Map(subjects.map((subject) => [subject.code, subject.label]));

  return (
    <ChildShell t={t} tab="home">
      {/* ------------------------------------------------- salutation et série */}
      <header className="ol-child-header">
        <div>
          <p className="ol-greeting">{t('child.home.hello')}</p>
          <h1 className="ol-greeting__name">
            {t('child.home.greeting', { name: child.first_name })}
          </h1>
        </div>
        {/* La pastille n'apparaît que s'il y a une série : « Série : 0 jour »
            n'encourage personne. L'or est réservé aux moments de réussite. */}
        {streak > 0 ? (
          <p className="ol-streak">
            {streak === 1 ? t('child.home.streak.one') : t('child.home.streak', { days: streak })}
          </p>
        ) : null}
      </header>

      {/* ------------------------------------------------- avatar et sa bulle
          Le message vient de `avatar_messages` : c'est une donnée, pas une
          phrase écrite dans l'écran. Sans message en attente, la bulle porte
          l'aide de lecture — jamais une bulle vide. */}
      <section className="ol-panel ol-panel--row">
        <Avatar choice={avatar.choice} shapes={avatar.shapes} size="medium" />
        <p className="ol-bubble">
          {avatar.message ? t(avatar.message.key, avatar.message.params) : t('reading.word.hint')}
        </p>
      </section>

      {/* ------------------------------------------------- exercice du jour */}
      {daily.available ? (
        <section className="ol-outline-card">
          <p className="ol-eyebrow">{t('child.home.daily')}</p>
          <h2 className="ol-card-title">
            {t('child.home.daily.title', {
              subject: subjectLabel.get(daily.subjectCode ?? '') ?? '',
            })}
          </h2>
          <p className="ol-card-meta">
            {daily.itemCount === 1
              ? t('child.home.daily.meta.one', { minutes: daily.minutes ?? 0 })
              : t('child.home.daily.meta', {
                  count: daily.itemCount ?? 0,
                  minutes: daily.minutes ?? 0,
                })}
          </p>
          <form action={startSessionAction}>
            <input name="subject_code" type="hidden" value={daily.subjectCode ?? ''} />
            <input name="kind" type="hidden" value="practice" />
            {/* Le seul aplat corail de l'écran. */}
            <button className="ol-button ol-button--accent ol-button--block" type="submit">
              {t('practice.start')}
            </button>
          </form>
        </section>
      ) : (
        <section className="ol-outline-card">
          <p className="ol-eyebrow">{t('child.home.daily')}</p>
          <p className="ol-card-meta">{t('child.home.daily.empty')}</p>
        </section>
      )}

      {/* ------------------------------------------------- mes matières */}
      <section className="ol-section">
        <h2 className="ol-section-label">{t('child.home.subjects')}</h2>
        <div className="ol-subject-row">
          {subjects.map((subject) => (
            <Link
              className="ol-subject-button"
              href={`/enfant/entrainement?matiere=${subject.code}`}
              key={subject.code}
            >
              {subject.shortLabel}
            </Link>
          ))}
        </div>
      </section>

      {/* ------------------------------------------------- reprendre */}
      <section className="ol-section">
        <h2 className="ol-section-label">{t('child.home.resume')}</h2>
        {resume.length === 0 ? (
          <p className="ol-card-meta">{t('child.home.resume.empty')}</p>
        ) : (
          <ul className="ol-list">
            {resume.map((entry) => (
              <li key={`${entry.type}-${entry.id}`}>
                <Link
                  className="ol-resource-card"
                  href={`/enfant/lire/${entry.type === 'lesson' ? 'lecon' : 'texte'}/${entry.slug}?page=${entry.lastPage}`}
                >
                  <h3 className="ol-resource-card__title">{entry.title}</h3>
                  <span className="ol-card-meta">
                    {t('resource.meta', {
                      subject: subjectLabel.get(entry.subjectCode) ?? '',
                      type: t(`resource.type.${entry.type}`),
                    })}
                  </span>
                  <ProgressBar
                    completed={false}
                    read={entry.pagesRead}
                    t={t}
                    total={entry.pagesTotal}
                  />
                </Link>
              </li>
            ))}
          </ul>
        )}
      </section>

      {/* ------------------------------------------------- sorties
          Discrètes et en bas : ce sont des gestes d'adulte, ou des gestes
          rares. L'aide, elle, reste atteignable sans condition et sans détour —
          une aide qu'il faut chercher ne sert à personne. */}
      <footer className="ol-row">
        <Link className="ol-button" href="/enfant/aide">
          {t('help.menu')}
        </Link>
        <Link className="ol-button" href="/enfant/reglages">
          {t('child.settings.menu')}
        </Link>
        <Link className="ol-button" href="/enfant/avatar">
          {t('avatar.menu')}
        </Link>
        <Link className="ol-button" href="/enfant/badges">
          {t('badges.menu')}
        </Link>
        <Link className="ol-button" href="/qui-joue">
          {t('child.switch')}
        </Link>
        {/* La sortie referme le verrou et redemande le code : c'est la seule
            façon de garantir que l'adulte est bien revenu devant l'écran. */}
        <form action={leaveChildModeAction}>
          <Submit label={t('child.home.exit')} />
        </form>
      </footer>
    </ChildShell>
  );
}
