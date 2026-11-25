import Link from 'next/link';
import { redirect } from 'next/navigation';
import { BadgeIcon } from '@/components/badge-icon';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { ProgressBar } from '@/components/progress-bar';
import { getActiveSubjects } from '@/lib/content';
import { subjectTone } from '@/lib/subject-tone';
import { getPage } from '@/lib/i18n';
import { getChildMetrics, getChildStreak, getToReview, listChildBadges } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';

/**
 * MES PROGRÈS, côté enfant.
 *
 * Ce qui est montré : ce qui a été fait et ce qui a été réussi. Ce qui ne l'est
 * pas : un pourcentage de bonnes réponses, un classement, une couleur rouge.
 * Un enfant qui lit « 42 % » n'apprend rien sur ce qu'il doit revoir, il
 * apprend seulement qu'il est mauvais.
 *
 * Les chiffres viennent de `child_progress`, calculée en base. Rien n'est
 * recalculé ici : la même règle servira à iOS et à Android.
 *
 * CE QUE LA REVUE DE LA PHASE D A CHANGÉ. L'écran était une colonne de 430 px
 * au milieu de 1 440, trois petites cartes identiques et une liste de phrases.
 * Trois défauts, et le même remède :
 *
 *   - LES CHIFFRES SONT GROS. C'est la seule chose qu'on vient voir ; écrits à
 *     la taille d'un paragraphe, ils se perdaient dans leur propre étiquette.
 *   - UNE BARRE PAR MATIÈRE. « 3 bonnes réponses sur 7 » demande un calcul ;
 *     une barre se lit sans compter. La phrase reste, sous la barre : jamais une
 *     information portée par la seule forme.
 *   - LA SÉRIE ET LES BADGES SONT ICI. C'est l'écran où un enfant vient voir ce
 *     qu'il a accompli ; sa série en cours et ses badges gagnés y ont plus leur
 *     place que sur l'accueil, où ils poussaient l'exercice du jour vers le bas.
 */
export const dynamic = 'force-dynamic';

export default async function ChildProgressPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/progres'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const [metrics, subjects, streak, badges, toReview] = await Promise.all([
    // UNE SEULE SOURCE pour les chiffres : `child_metrics`, en base, comptée
    // par QUESTION. L'écran de fin de série lit la même fonction, et les deux
    // ne peuvent donc plus se contredire (revue de la phase D, point 15).
    getChildMetrics(client, child.id),
    getActiveSubjects(client, locale),
    getChildStreak(client, child.id),
    listChildBadges(client, locale, child.id),
    // CE QUI A RÉSISTÉ. Les trois chiffres au-dessus comptent le MEILLEUR
    // résultat par question : une erreur corrigée disparaît, et c'est voulu.
    // Ils ne peuvent donc jamais montrer ce qui a coincé (recette du
    // 11 novembre 2026, n° 13). Cette liste répond à l'autre question, et ne
    // change aucun nombre.
    getToReview(client, locale, child.id),
  ]);

  const earned = badges.filter((badge) => badge.earned);

  return (
    <ChildShell t={t} tab="progress" wide>
      <h1 className="ol-screen-title">{t('progress.title')}</h1>

      {metrics.exercisesAttempted === 0 ? (
        <Card>
          <p className="ol-prose">{t('progress.empty')}</p>
        </Card>
      ) : (
        <>
          {/* LES TROIS CHIFFRES, EN GRAND. L'étiquette est au-dessus et en
              petit : c'est le chiffre qu'on cherche, pas son nom. */}
          <div className="ol-stat-row">
            <p className="ol-stat">
              <span className="ol-stat__label">{t('progress.answered')}</span>
              <span className="ol-stat__value">{metrics.exercisesAttempted}</span>
            </p>
            <p className="ol-stat">
              <span className="ol-stat__label">{t('progress.correct')}</span>
              <span className="ol-stat__value">{metrics.solved}</span>
            </p>
            <p className="ol-stat">
              <span className="ol-stat__label">{t('progress.without.hints')}</span>
              <span className="ol-stat__value">{metrics.solvedWithoutHints}</span>
            </p>
          </div>

          {/* La série en cours, quand il y en a une. L'or est réservé aux
              moments de réussite, et une série en est un. */}
          {streak > 0 ? (
            <p className="ol-streak">{t('child.home.streak', { days: streak })}</p>
          ) : null}

          <section className="ol-section">
            <h2 className="ol-section-label">{t('progress.by.subject')}</h2>
            <ul className="ol-list">
              {subjects.map((subject, index) => {
                const row = metrics.bySubject[subject.code];
                if (!row) return null;
                return (
                  <li className="ol-panel ol-subject-progress" key={subject.code}>
                    <h3 className="ol-card-title">{subject.label}</h3>
                    {/* Une barre par matière, et la phrase dessous : la barre se
                        lit d'un coup d'oeil, la phrase reste pour le lecteur
                        d'écran et pour qui préfère les chiffres. */}
                    <ProgressBar
                      completed={false}
                      label={t('progress.ratio', {
                        correct: String(row.solved),
                        total: String(row.attempted),
                      })}
                      read={row.solved}
                      t={t}
                      tone={subjectTone(index)}
                      total={row.attempted}
                    />
                  </li>
                );
              })}
            </ul>
          </section>

          {toReview.length > 0 ? (
            <section className="ol-section">
              <h2 className="ol-section-label">{t('progress.review.title')}</h2>
              {/* « À revoir » et non « Erreurs » : c'est une invitation, pas un
                  bulletin. Ni score, ni pourcentage, ni rouge — la charte
                  l'interdit, et un enfant qui lit « 42 % » n'apprend que
                  qu'il est mauvais. */}
              <p className="ol-prose">{t('progress.review.intro')}</p>
              <ul className="ol-list">
                {toReview.map((item) => {
                  const subject = subjects.find((row) => row.code === item.subjectCode);
                  return (
                    <li className="ol-panel" key={item.exerciseId}>
                      {subject ? <h3 className="ol-card-title">{subject.label}</h3> : null}
                      <p className="ol-prose">{item.prompt}</p>
                    </li>
                  );
                })}
              </ul>
            </section>
          ) : null}

          {earned.length > 0 ? (
            <section className="ol-section">
              <h2 className="ol-section-label">{t('progress.badges')}</h2>
              <ul className="ol-badge-row">
                {earned.map((badge) => (
                  <li className="ol-badge-chip ol-badge-chip--earned" key={badge.code}>
                    <BadgeIcon name={badge.iconName} />
                    <span className="ol-badge-chip__name">{badge.label}</span>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
        </>
      )}

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
        <Link className="ol-button ol-button--primary" href="/enfant/entrainement">
          {t('child.menu.practice')}
        </Link>
      </nav>
    </ChildShell>
  );
}
