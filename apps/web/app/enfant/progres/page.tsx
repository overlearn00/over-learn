import Link from 'next/link';
import { redirect } from 'next/navigation';
import { BadgeIcon } from '@/components/badge-icon';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { ProgressBar } from '@/components/progress-bar';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getChildStreak, listChildBadges } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  isParentUnlocked,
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

interface Progress {
  answered?: number;
  correct?: number;
  without_hints?: number;
  minutes_spent?: number;
  by_subject?: Record<string, { answered: number; correct: number }>;
}

export default async function ChildProgressPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect(childEntryPath('/enfant/progres'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const [{ data }, subjects, streak, badges] = await Promise.all([
    client.rpc('child_progress', { p_child_id: child.id }),
    getActiveSubjects(client, locale),
    getChildStreak(client, child.id),
    listChildBadges(client, locale, child.id),
  ]);

  const progress = (data ?? {}) as Progress;
  const answered = progress.answered ?? 0;
  const earned = badges.filter((badge) => badge.earned);

  return (
    <ChildShell t={t} tab="progress" wide>
      <h1 className="ol-screen-title">{t('progress.title')}</h1>

      {answered === 0 ? (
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
              <span className="ol-stat__value">{answered}</span>
            </p>
            <p className="ol-stat">
              <span className="ol-stat__label">{t('progress.correct')}</span>
              <span className="ol-stat__value">{progress.correct ?? 0}</span>
            </p>
            <p className="ol-stat">
              <span className="ol-stat__label">{t('progress.without.hints')}</span>
              <span className="ol-stat__value">{progress.without_hints ?? 0}</span>
            </p>
          </div>

          {/* La série en cours, quand il y en a une. L'or est réservé aux
              moments de réussite, et une série en est un. */}
          {streak > 0 ? (
            <p className="ol-streak">
              {streak === 1 ? t('child.home.streak.one') : t('child.home.streak', { days: streak })}
            </p>
          ) : null}

          <section className="ol-section">
            <h2 className="ol-section-label">{t('progress.by.subject')}</h2>
            <ul className="ol-list">
              {subjects.map((subject) => {
                const row = progress.by_subject?.[subject.code];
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
                        correct: String(row.correct),
                        total: String(row.answered),
                      })}
                      read={row.correct}
                      t={t}
                      total={row.answered}
                    />
                  </li>
                );
              })}
            </ul>
          </section>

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
