import Link from 'next/link';
import { redirect } from 'next/navigation';
import { ChildShell } from '@/components/child-shell';
import { Card } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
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

  const { data } = await client.rpc('child_progress', { p_child_id: child.id });
  const progress = (data ?? {}) as Progress;
  const answered = progress.answered ?? 0;
  const subjects = await getActiveSubjects(client, locale);

  return (
    <ChildShell t={t} tab="progress">
      <h1 className="ol-screen-title">{t('progress.title')}</h1>

      {answered === 0 ? (
        <Card>
          <p className="ol-prose">{t('progress.empty')}</p>
        </Card>
      ) : (
        <>
          <div className="ol-grid">
            <Card>
              <p className="ol-muted">{t('progress.answered')}</p>
              <p>{answered}</p>
            </Card>
            <Card>
              <p className="ol-muted">{t('progress.correct')}</p>
              <p>{progress.correct ?? 0}</p>
            </Card>
            <Card>
              <p className="ol-muted">{t('progress.without.hints')}</p>
              <p>{progress.without_hints ?? 0}</p>
            </Card>
          </div>

          <h2>{t('progress.by.subject')}</h2>
          <ul className="ol-list">
            {subjects.map((subject) => {
              const row = progress.by_subject?.[subject.code];
              if (!row) return null;
              return (
                <li key={subject.code}>
                  <Card>
                    <h3>{subject.label}</h3>
                    <p className="ol-muted">
                      {t('progress.ratio', {
                        correct: String(row.correct),
                        total: String(row.answered),
                      })}
                    </p>
                  </Card>
                </li>
              );
            })}
          </ul>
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
