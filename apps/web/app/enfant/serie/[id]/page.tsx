import Link from 'next/link';
import { notFound, redirect } from 'next/navigation';
import { answerAction, endSessionAction } from '@/app/enfant/serie/[id]/actions';
import { ChildShell } from '@/components/child-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { listExercises, type Exercise } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { childEntryPath, isParentUnlocked, requireOnboardedParent } from '@/lib/session';

/**
 * LE LECTEUR D'EXERCICE.
 *
 * Où en est-on ? La page ne garde aucun état : elle le redemande à la base à
 * chaque affichage, par `attempt_session_state`. Un état gardé dans le
 * navigateur serait perdu au rechargement, et surtout modifiable.
 *
 * Quand montre-t-on l'explication ? Dès que la question est RÉGLÉE : bonne
 * réponse, ou essais épuisés. Pas avant. L'afficher après un premier essai
 * raté donnerait la réponse juste avant le second essai, et le second essai ne
 * mesurerait plus rien. La règle du produit — « chaque exercice s'explique » —
 * est tenue : aucune question ne se termine sans son explication.
 */
export const dynamic = 'force-dynamic';

interface ItemState {
  exercise_id: string;
  item_index: number;
  tries: number;
  correct: boolean;
}

interface SessionState {
  ended: boolean;
  max_tries: number;
  show_timer: boolean;
  items: ItemState[];
}

export default async function SessionPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ e?: string; f?: string; x?: string; left?: string }>;
}) {
  const { id } = await params;
  const { e, f, x, left } = await searchParams;

  const { client, userId, state: account } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, account.locale);

  if (await isParentUnlocked(userId)) redirect(childEntryPath(`/enfant/serie/${id}`));

  // La RLS ne rend que les séries des enfants de ce compte : une série devinée
  // ne rend rien, et on tombe sur la page introuvable.
  const { data: session } = await client
    .from('attempt_sessions')
    .select('id, child_id, subject_code, level_code, text_id, kind, ended_at')
    .eq('id', id)
    .maybeSingle();

  if (!session) notFound();

  const { data: rawState, error: stateError } = await client.rpc('attempt_session_state', {
    p_session_id: id,
  });

  if (stateError || !rawState) notFound();

  const sessionState = rawState as unknown as SessionState;
  const byExercise = new Map(sessionState.items.map((item) => [item.exercise_id, item]));

  // Une série rattachée à un texte ne pose QUE les questions de ce texte : sans
  // ce filtre, l'enfant verrait arriver une question sur un texte qu'il n'a pas
  // sous les yeux.
  const exercises = await listExercises(client, locale, {
    levelCode: session.level_code ?? '',
    ...(session.subject_code ? { subjectCode: session.subject_code } : {}),
    ...(session.text_id ? { textId: session.text_id } : {}),
    /*
      Une série de POSITIONNEMENT ne pose que des exercices de ce type, toutes
      matières confondues. Sans ce filtre, le test de positionnement servirait
      les mêmes questions que l'entraînement — et ne positionnerait rien.
    */
    types:
      session.kind === 'placement'
        ? ['positioning']
        : session.text_id
          ? ['comprehension']
          : ['reformulation', 'comprehension'],
  });

  const isSettled = (exercise: Exercise): boolean => {
    const item = byExercise.get(exercise.id);
    if (!item) return false;
    return item.correct || item.tries >= sessionState.max_tries;
  };

  const current = exercises.find((exercise) => !isSettled(exercise));
  const settledCount = exercises.filter(isSettled).length;
  const correctCount = exercises.filter((exercise) => byExercise.get(exercise.id)?.correct).length;

  // ------------------------------------------------- retour sur la réponse
  // La question qui vient d'être réglée n'est plus la question « en cours » :
  // l'état recalculé désigne déjà la suivante. On affiche donc le retour sur
  // CELLE qu'on vient de quitter, sinon l'explication disparaîtrait au moment
  // précis où elle doit être lue.
  const answered = f && x ? exercises.find((exercise) => exercise.id === x) : undefined;
  const triesLeft = Number(left ?? '0');
  const settledFeedback = answered && isSettled(answered) ? answered : undefined;

  if (settledFeedback) {
    const wasCorrect = byExercise.get(settledFeedback.id)?.correct === true;

    return (
      <ChildShell t={t} tab="exercises">
        <h1 className="ol-screen-title">{t('practice.title')}</h1>
        <Card>
          <p className="ol-prose">{settledFeedback.prompt}</p>
          <p
            aria-live="polite"
            className={`ol-alert ol-alert--${wasCorrect ? 'success' : 'error'}`}
          >
            {t(wasCorrect ? 'practice.correct' : 'practice.wrong')}
          </p>
          <h2>{t('practice.explanation')}</h2>
          <p className="ol-prose">{settledFeedback.explanation}</p>
          {/* Recharger la série suffit : l'état recalculé désignera la suite. */}
          <Link className="ol-button ol-button--primary" href={`/enfant/serie/${id}`}>
            {current ? t('practice.next') : t('practice.finish')}
          </Link>
        </Card>
      </ChildShell>
    );
  }

  // ------------------------------------------------------------ fin de série
  if (!current || session.ended_at) {
    return (
      <ChildShell t={t} tab="exercises">
        <h1 className="ol-screen-title">{t('practice.done.title')}</h1>
        <Card>
          <p className="ol-prose">
            {t('practice.done.summary', {
              correct: String(correctCount),
              total: String(exercises.length),
            })}
          </p>
          {/*
            Fin d'un POSITIONNEMENT : on dit le score et on dit aussi ce qui ne
            se passe pas. Le niveau n'est pas changé — la règle qui traduirait
            un score en niveau suggéré n'est pas tranchée, et un enfant déplacé
            sur un critère inventé serait pire qu'un enfant non positionné.
          */}
          {session.kind === 'placement' ? (
            <p className="ol-prose">{t('practice.placement.done')}</p>
          ) : null}
        </Card>
        <div className="ol-row">
          {session.ended_at ? (
            <Link className="ol-button ol-button--primary" href="/enfant/progres">
              {t('child.menu.progress')}
            </Link>
          ) : (
            <form action={endSessionAction}>
              <input name="session_id" type="hidden" value={id} />
              <Submit label={t('practice.finish')} variant="primary" />
            </form>
          )}
          <Link className="ol-button" href="/enfant/entrainement">
            {t('practice.again')}
          </Link>
        </div>
      </ChildShell>
    );
  }

  // Question encore en cours : il reste un essai. On annonce l'erreur, mais pas
  // l'explication — la donner ici rendrait le second essai sans objet.
  const stillTrying = f === 'wrong' && x === current.id && triesLeft > 0;

  return (
    <ChildShell t={t} tab="exercises">
      <h1 className="ol-screen-title">{t('practice.title')}</h1>
      <p className="ol-muted">
        {t('practice.question.counter', {
          current: String(settledCount + 1),
          total: String(exercises.length),
        })}
      </p>

      <FormStatus errorKey={e} t={t} />

      <Card>
        <p className="ol-prose">{current.prompt}</p>

        <form action={answerAction}>
          <input name="session_id" type="hidden" value={id} />
          <input name="exercise_id" type="hidden" value={current.id} />

          {stillTrying ? (
            <p aria-live="polite" className="ol-alert ol-alert--error">
              {t('practice.try.again', { count: String(triesLeft) })}
            </p>
          ) : null}

          <fieldset className="ol-stack ol-stack--tight">
            <legend className="ol-muted">{t('practice.choose.answer')}</legend>
            {current.choices.map((choice) => (
              <label className="ol-choice" htmlFor={`choice-${choice.id}`} key={choice.id}>
                <input id={`choice-${choice.id}`} name="choice_id" type="radio" value={choice.id} />
                <span>{choice.label}</span>
              </label>
            ))}
          </fieldset>

          <Submit label={t('practice.answer')} variant="primary" />
        </form>
      </Card>

      <nav className="ol-row">
        <form action={endSessionAction}>
          <input name="session_id" type="hidden" value={id} />
          <Submit label={t('practice.finish')} />
        </form>
      </nav>
    </ChildShell>
  );
}
