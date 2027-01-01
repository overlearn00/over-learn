import Link from 'next/link';
import { EmptyState } from '@/components/empty-state';
import { notFound } from 'next/navigation';
import { ParentShell } from '@/components/parent-shell';
import { Card } from '@/components/ui';
import { getActiveSubjects } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getChildMetrics, getToReview } from '@/lib/resources';
import { requireUnlockedParent } from '@/lib/session';
import { formatDate } from '@over-learn/i18n';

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

export default async function ParentChildProgressPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const { client, state } = await requireUnlockedParent(`/espace-parent/enfants/${id}/progres`);
  const { locale, t } = await getPage(client, state.locale);

  // Filtré sur le compte, et pas seulement sur l'identifiant : un membre
  // d'équipe lisait tous les enfants (règle retirée depuis, ADR 0097), et
  // cette page lui aurait montré la progression de l'enfant d'une autre
  // famille dont il aurait tapé l'identifiant (audit de la PR 18, point 3).
  // Le filtre n'est plus recopié ici : il est dans `child_for_device`, qui
  // rend `null` pour un profil d'une autre famille (ADR 0055).
  const { data } = await client.rpc('child_for_device', { p_child_id: id });
  if (!data) notFound();
  const child = data as unknown as { id: string; first_name: string };

  /*
    LES MÊMES CHIFFRES QUE L'ENFANT, parce que c'est la même fonction.

    Avant la revue de la phase D, cet écran lisait `child_progress`, qui
    comptait des LIGNES de `attempts` : un parent et son enfant regardaient la
    même série et lisaient deux nombres différents. Le parent demandait alors à
    qui il devait croire, et la bonne réponse était « à personne ».
  */
  const metrics = await getChildMetrics(client, id);
  // CE QUI A RÉSISTÉ. C'est au parent que le site public promet de montrer
  // « ce qui reste à revoir », et les trois chiffres ne peuvent pas le dire :
  // ils comptent le meilleur résultat par question (recette du 11 novembre
  // 2026, n° 13).
  const toReview = await getToReview(client, locale, id);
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

      {metrics.exercisesAttempted === 0 ? (
        <EmptyState
          body={t('progress.parent.empty')}
          kind="activity"
          title={t('progress.parent.empty.title')}
        />
      ) : (
        <>
          <div className="ol-grid">
            <Card>
              <p className="ol-muted">{t('progress.answered')}</p>
              <p>{metrics.exercisesAttempted}</p>
            </Card>
            <Card>
              <p className="ol-muted">{t('progress.correct')}</p>
              <p>{metrics.solved}</p>
            </Card>
            <Card>
              <p className="ol-muted">{t('progress.without.hints')}</p>
              <p>{metrics.solvedWithoutHints}</p>
            </Card>
            <Card>
              <p className="ol-muted">{t('progress.minutes')}</p>
              <p>{metrics.minutesSpent}</p>
            </Card>
          </div>

          <h2>{t('progress.by.subject')}</h2>
          <ul className="ol-list">
            {subjects.map((subject) => {
              const row = metrics.bySubject[subject.code];
              if (!row) return null;
              return (
                <li key={subject.code}>
                  <Card>
                    <h3>{subject.label}</h3>
                    <p className="ol-muted">
                      {t('progress.ratio', {
                        correct: String(row.solved),
                        total: String(row.attempted),
                      })}
                    </p>
                  </Card>
                </li>
              );
            })}
          </ul>

          {toReview.length > 0 ? (
            <>
              <h2>{t('progress.review.title')}</h2>
              <p className="ol-prose">{t('progress.review.intro')}</p>
              <ul className="ol-list">
                {toReview.map((item) => {
                  const subject = subjects.find((row) => row.code === item.subjectCode);
                  return (
                    <li key={item.exerciseId}>
                      <Card>
                        {subject ? <h3>{subject.label}</h3> : null}
                        <p className="ol-prose">{item.prompt}</p>
                      </Card>
                    </li>
                  );
                })}
              </ul>
            </>
          ) : null}
        </>
      )}

      <Card>
        <h2>{t('placement.title')}</h2>
        {suggested ? (
          <p className="ol-prose">{t('placement.suggestion', { level: suggested })}</p>
        ) : placement?.ended_at ? (
          // Aucune règle ne traduit encore un score en niveau : on dit que le test
          // a eu lieu, sans rien en conclure.
          <p className="ol-prose">
            {t('placement.taken', {
              date: formatDate(placement.ended_at, locale, {
                dateStyle: 'long',
                timeZone: state.timezone,
              }),
            })}
          </p>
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
