import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Avatar } from '@/components/avatar';
import { BadgeRail } from '@/components/badge-rail';
import { ChildProfileMenu } from '@/components/child-profile-menu';
import { Icon } from '@/components/icon';
import { ChildShell } from '@/components/child-shell';
import { FamilyTimezone } from '@/components/family-timezone';
import { ProgressBar } from '@/components/progress-bar';
import { getActiveSubjects } from '@/lib/content';
import { subjectTone } from '@/lib/subject-tone';
import { getPage } from '@/lib/i18n';
import {
  getAvatarState,
  getChildStreak,
  getDailyExercise,
  getResumeReading,
  listChildBadges,
} from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';
import { startSessionAction } from '@/app/enfant/entrainement/actions';

/**
 * ACCUEIL DE L'ÉLÈVE — la maquette d'Aïda, écran 1.
 *
 * TOUT CE QUI EST CALCULÉ VIENT DE LA BASE. L'exercice du jour, la série en
 * cours, les ressources à reprendre, les badges : autant de fonctions SQL,
 * autant de règles qui s'appliqueront à iOS et Android sans être réécrites.
 * Cette page choisit un ordre d'affichage, et rien d'autre.
 *
 * L'ORDRE, JUSTEMENT, A CHANGÉ À LA REVUE DE LA PHASE D. Sur un téléphone,
 * l'avatar, la série, l'aide et les badges occupaient le premier écran, et
 * « Exercice du jour » arrivait après : l'élève devait faire défiler pour
 * trouver la seule chose qu'il vient faire. Le contenu passe donc EN PREMIER
 * dans le document ; à partir de 1024 px, la colonne latérale se range à droite
 * par un placement explicite de grille, exactement comme avant.
 *
 * UNE SEULE SALUTATION. « Bonjour » puis « Salut Lina » disaient deux fois la
 * même chose, à deux tailles. Il n'en reste qu'une, et c'est celle qui porte le
 * prénom.
 *
 * UNE SEULE COULEUR D'ACCENT : le corail n'habille que l'action qui fait
 * avancer. Les matières sont au contour, les ressources sur fond crème. C'est la
 * règle de la charte, et c'est aussi ce qui fait que l'enfant sait où aller.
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
  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const [subjects, streak, daily, resume, avatar, badges] = await Promise.all([
    getActiveSubjects(client, locale),
    getChildStreak(client, child.id),
    getDailyExercise(client, child.id),
    getResumeReading(client, locale, child.id),
    getAvatarState(client, child.id),
    listChildBadges(client, locale, child.id),
  ]);

  const subjectLabel = new Map(subjects.map((subject) => [subject.code, subject.label]));
  const dailySubject = subjectLabel.get(daily.subjectCode ?? '') ?? '';

  return (
    <ChildShell t={t} tab="home" wide>
      <FamilyTimezone known={state.timezone} />
      {/* ------------------------------------------------- salutation et profil */}
      <header className="ol-child-header">
        <h1 className="ol-greeting__name">
          {t('child.home.greeting', { name: child.first_name })}
        </h1>
        {/* Les six sorties de l'écran tiennent dans un menu, derrière l'avatar
            et le prénom — ce que l'enfant reconnaît avant de savoir lire. Elles
            occupaient trois lignes au bas de l'accueil, et « Sortir du mode
            enfant » y avait le même poids que « Mes badges ». */}
        <ChildProfileMenu
          avatar={avatar}
          labels={{
            settings: t('child.settings.menu'),
            avatar: t('avatar.menu'),
            badges: t('badges.menu'),
            switchChild: t('child.switch'),
            exit: t('child.home.exit'),
          }}
          name={child.first_name}
        />
      </header>

      <div className="ol-child-columns">
        <div className="ol-child-columns__main">
          {/* ------------------------------------------------- exercice du jour
              Trois états, et ils ne disent pas la même chose : il y a une série
              à faire, elle est déjà faite (on en propose une autre), ou il n'y
              a rien de publié pour ce niveau. */}
          {daily.available ? (
            <section className="ol-outline-card">
              <p className="ol-eyebrow">{t('child.home.daily')}</p>

              {daily.doneToday ? (
                <>
                  {/* L'ÉTAT « FAIT » EXISTE. Avant la revue de la phase D,
                      l'accueil reproposait « Commencer » comme si la série du
                      jour n'avait pas eu lieu : l'élève qui venait de finir
                      n'avait aucun retour, et celui qui voulait continuer ne
                      savait pas que c'en était une autre. */}
                  <p className="ol-done-badge">
                    <Icon name="done" />
                    {t('child.home.daily.done')}
                  </p>
                  <h2 className="ol-card-title">{t('child.home.daily.another')}</h2>
                  <p className="ol-card-meta">
                    {t('child.home.daily.another.meta', { subject: dailySubject })}
                  </p>
                </>
              ) : (
                <>
                  <h2 className="ol-card-title">
                    {t('child.home.daily.title', { subject: dailySubject })}
                  </h2>
                  {/* Le pluriel est dans le texte (`{count, plural, …}`), résolu
                      par le traducteur avec la règle de la langue : l'écran ne
                      choisit plus entre deux clés. */}
                  <p className="ol-card-meta">
                    {t('child.home.daily.meta', {
                      count: daily.itemCount ?? 0,
                      minutes: daily.minutes ?? 0,
                    })}
                  </p>
                </>
              )}

              <form action={startSessionAction}>
                <input name="subject_code" type="hidden" value={daily.subjectCode ?? ''} />
                <input name="kind" type="hidden" value="practice" />
                {/* Le seul aplat corail de l'écran. Une fois la série du jour faite,
                    il dit la même chose que l'écran de fin : « Faire une autre
                    série ». « Recommencer » laissait croire qu'on refaisait la
                    même. */}
                <button className="ol-button ol-button--accent ol-button--block" type="submit">
                  {daily.doneToday ? t('practice.done.next') : t('practice.start')}
                </button>
              </form>
            </section>
          ) : (
            <section className="ol-outline-card">
              <p className="ol-eyebrow">{t('child.home.daily')}</p>
              {daily.doneToday ? (
                <p className="ol-done-badge">
                  <Icon name="done" />
                  {t('child.home.daily.done')}
                </p>
              ) : null}
              <p className="ol-card-meta">{t('child.home.daily.empty')}</p>
            </section>
          )}

          {/* ------------------------------------------------- mes matières */}
          <section className="ol-section">
            <h2 className="ol-section-label">{t('child.home.subjects')}</h2>
            <div className="ol-subject-row">
              {/* UNE COULEUR PAR MATIÈRE, prise dans l'ordre d'affichage des
                  matières (voir lib/subject-tone.ts). Le nom reste écrit dans
                  la pastille : la couleur aide à retrouver, elle ne dit
                  rien à elle seule. */}
              {subjects.map((subject, index) => (
                <Link
                  className="ol-subject-button"
                  data-subject-tone={subjectTone(index)}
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
        </div>

        {/* --------------------------------------------- la colonne de droite
            Sur un téléphone, elle vient APRÈS le contenu : l'exercice du jour
            ouvre l'écran. À partir de 1024 px, elle se range à droite et reste
            visible pendant qu'on fait défiler le reste. Même balisage dans les
            deux cas. */}
        <aside className="ol-child-rail">
          {/* Le message est CHOISI PAR LA BASE (`avatar_message_today`) : celui
              du jour de la famille, sinon un message neutre. L'écran affiche,
              il ne décide pas — « Bravo ! Tu viens de gagner un badge » ne
              reste plus affiché le lendemain. */}
          <section className="ol-panel ol-panel--row">
            <Avatar choice={avatar.choice} shapes={avatar.shapes} size="medium" />
            <p className="ol-bubble">{t(avatar.message.key, avatar.message.params)}</p>
          </section>

          {/* La pastille n'apparaît que s'il y a une série : « Série : 0 jour »
              n'encourage personne. L'or est réservé aux moments de réussite. */}
          {streak > 0 ? (
            <p className="ol-streak">{t('child.home.streak', { days: streak })}</p>
          ) : null}

          {/* L'AIDE RESTE SUR L'ÉCRAN, hors du menu. Une aide qu'il faut
              d'abord trouver ne sert à personne : c'est le seul lien dont on
              peut avoir besoin dans l'urgence. */}
          <Link className="ol-button" href="/enfant/aide">
            <Icon name="help" />
            {t('help.menu')}
          </Link>

          {/* LES BADGES GAGNÉS D'ABORD. La carte annonçait « À gagner » alors
              que « Premier pas » venait d'être gagné. */}
          <BadgeRail
            badges={badges}
            labels={{
              title: t('badges.menu'),
              earned: t('badges.earned'),
              toEarn: t('badges.to.earn'),
              all: t('badges.see.all'),
              none: t('badges.rail.none'),
            }}
          />
        </aside>
      </div>
    </ChildShell>
  );
}
