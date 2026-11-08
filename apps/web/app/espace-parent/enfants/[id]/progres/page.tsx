import Link from 'next/link';
import { notFound } from 'next/navigation';
import { ParentShell } from '@/components/parent-shell';
import { Card } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { requireUnlockedParent } from '@/lib/session';

/**
 * PROGRESSION D'UN ENFANT, côté parent, derrière le code parental.
 *
 * Ce que le parent voit par défaut : des agrégats, et les matières où ça
 * accroche. Pas chaque réponse. Ce n'est pas une politesse d'interface : la
 * RLS ferme la lecture des tentatives tant que `attempts_parent_visibility`
 * vaut « aggregate ». Même en passant par l'API REST, le détail ne sort pas.
 *
 * Le choix est explicité à l'écran plutôt que caché : un parent qui ne trouve
 * pas le détail doit comprendre que c'est un choix, et lequel.
 */
export const dynamic = 'force-dynamic';

interface Progress {
  answered?: number;
  correct?: number;
  without_hints?: number;
  minutes_spent?: number;
  by_subject?: Record<string, { answered: number; correct: number }>;
}

export default async function ParentChildProgressPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const { client, state } = await requireUnlockedParent(`/espace-parent/enfants/${id}/progres`);
  const { locale, t } = await getPage(client, state.locale);

  const { data: child } = await client
    .from('children')
    .select('id, first_name')
    .eq('id', id)
    .maybeSingle();

  if (!child) notFound();

  const { data } = await client.rpc('child_progress', { p_child_id: id });
  const progress = (data ?? {}) as Progress;
  const answered = progress.answered ?? 0;
  const subjects = await getActiveSubjects(client, locale);

  // Le dernier test de positionnement, s'il y en a un : son résultat est une
  // suggestion que seul le parent applique.
  const { data: placement } = await client
    .from('attempt_sessions')
    .select('id, result, ended_at')
    .eq('child_id', id)
    .eq('kind', 'placement')
    .not('ended_at', 'is', null)
    .order('ended_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  const suggested = (placement?.result as { suggested_level?: string } | null)?.suggested_level;

  return (
    <ParentShell
      accountName={state.display_name}
      client={client}
      current="children"
      locale={locale}
      staffRole={state.staff_role}
      t={t}
    >
      <h1>{t('progress.parent.title', { name: child.first_name })}</h1>

      {answered === 0 ? (
        <Card>
          <p className="ol-muted">{t('progress.parent.empty')}</p>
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
            <Card>
              <p className="ol-muted">{t('progress.minutes')}</p>
              <p>{progress.minutes_spent ?? 0}</p>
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

      <Card>
        <h2>{t('placement.title')}</h2>
        {suggested ? (
          <p className="ol-prose">{t('placement.suggestion', { level: suggested })}</p>
        ) : (
          <p className="ol-muted">{t('placement.none')}</p>
        )}
      </Card>

      <p className="ol-muted ol-prose">{t('progress.aggregate.note')}</p>

      <nav className="ol-row">
        <Link className="ol-button" href="/espace-parent/enfants">
          {t('common.back')}
        </Link>
      </nav>
    </ParentShell>
  );
}
