import Link from 'next/link';
import { notFound, redirect } from 'next/navigation';
import { answerAction, endSessionAction } from '@/app/enfant/serie/[id]/actions';
import { AnswerCards } from '@/components/answer-cards';
import { BadgeIcon } from '@/components/badge-icon';
import { Avatar } from '@/components/avatar';
import { ChildShell } from '@/components/child-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { listExercises, type Exercise } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getAvatarState, getChildMetrics, RESOURCE_SEGMENT } from '@/lib/resources';
import { childEntryPath, mustEnterChildMode, requireOnboardedParent } from '@/lib/session';
import { DEFAULT_LOCALE } from '@over-learn/i18n';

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
 *
 * LA BONNE RÉPONSE EST DITE, elle aussi, et au même moment (revue de la phase
 * D). Elle ne vient pas d'une colonne — un client ne peut pas lire
 * `correct_choice_id` — mais de `settled_exercise_answer`, qui ne répond que
 * sur une question déjà réglée dans CETTE série.
 */
export const dynamic = 'force-dynamic';

interface ItemState {
  exercise_id: string;
  item_index: number;
  /** Les RÉPONSES, pas les lignes : un saut n'est pas un essai. */
  tries: number;
  correct: boolean;
  /** La question a été écartée : elle est réglée, on ne la repose pas. */
  skipped: boolean;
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
  searchParams: Promise<{ e?: string; i?: string; f?: string; x?: string; left?: string }>;
}) {
  const { id } = await params;
  const { e, i, f, x, left } = await searchParams;

  const { client, userId, state: account } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, account.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath(`/enfant/serie/${id}`));

  // La RLS ne rend que les séries des enfants de ce compte : une série devinée
  // ne rend rien, et on tombe sur la page introuvable.
  const { data: session } = await client
    .from('attempt_sessions')
    .select('id, child_id, subject_code, level_code, text_id, kind, started_at, ended_at')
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
    // Sautée vaut réglée : on l'a écartée, on ne la repose pas.
    return item.correct || item.skipped || item.tries >= sessionState.max_tries;
  };

  const current = exercises.find((exercise) => !isSettled(exercise));
  const settledCount = exercises.filter(isSettled).length;

  /**
   * « RELIRE LE TEXTE » — l'adresse du texte source de la question.
   *
   * Le défaut relevé à la revue : l'exercice du jour s'ouvre sur une MATIÈRE,
   * pas sur un texte. Une question de compréhension rattachée à un texte
   * arrivait donc sans le passage — « Pourquoi Lina hésite-t-elle au rayon
   * fruits ? » posée à quelqu'un qui n'a jamais vu Lina.
   *
   * Le retour est transporté dans l'adresse (`?retour=`) et non dans un état :
   * l'écran de lecture n'a alors rien à retenir, et le bouton d'action y
   * ramène à LA MÊME question — l'état de la série vit en base, il n'a pas
   * bougé pendant la relecture.
   */
  const rereadHref = (exercise: Exercise): string | null =>
    exercise.textSlug
      ? `/enfant/lire/${RESOURCE_SEGMENT.text}/${exercise.textSlug}?retour=${encodeURIComponent(
          `/enfant/serie/${id}`,
        )}`
      : null;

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
    const [avatar, { data: correctChoiceId }] = await Promise.all([
      getAvatarState(client, session.child_id),
      // La base ne répond que sur une question réglée : tant qu'un essai reste,
      // elle rend `null` et l'écran n'a rien à afficher.
      client.rpc('settled_exercise_answer', {
        p_session_id: id,
        p_exercise_id: settledFeedback.id,
      }),
    ]);

    const correctLabel =
      settledFeedback.choices.find((choice) => choice.id === correctChoiceId)?.label ?? null;
    const reread = rereadHref(settledFeedback);

    return (
      <ChildShell t={t} tab="exercises" wide>
        <div className="ol-focus">
          <h1 className="ol-screen-title">{t('practice.title')}</h1>

          {/*
            LE PANNEAU DE RETOUR.
            Il porte la couleur d'état sur son FOND, et non sur un seul filet :
            c'est le moment de l'écran où l'enfant cherche d'abord « est-ce que
            c'est bon ? », avant même de lire. Mais jamais la couleur seule — la
            phrase le dit (« Bien vu ! », « Pas tout à fait… »), et l'avatar est
            là dans les deux cas, parce qu'un compagnon qui disparaît quand on
            se trompe n'est pas un compagnon.
          */}
          <section className={`ol-feedback ol-feedback--${wasCorrect ? 'success' : 'error'}`}>
            <div className="ol-feedback__head">
              <Avatar choice={avatar.choice} shapes={avatar.shapes} size="small" />
              <p aria-live="polite" className="ol-feedback__verdict">
                {t(wasCorrect ? 'practice.correct' : 'practice.wrong')}
              </p>
            </div>

            <p className="ol-prose ol-question">{settledFeedback.prompt}</p>

            {/* LA BONNE RÉPONSE, AVANT le « pourquoi ». Un élève qui s'est
                trompé deux fois lit d'abord ce qu'il fallait répondre ;
                l'explication n'a de sens qu'une fois la réponse connue. */}
            {correctLabel ? (
              <p className="ol-prose ol-answer-reveal">
                {t('practice.correct.answer', { answer: correctLabel })}
              </p>
            ) : null}

            <h2 className="ol-card-title">{t('practice.explanation')}</h2>
            <p className="ol-prose">{settledFeedback.explanation}</p>

            {/* Recharger la série suffit : l'état recalculé désignera la suite.
                C'est l'action qui fait avancer, donc le corail de l'écran. */}
            <Link
              className="ol-button ol-button--accent ol-button--block ol-button--tall"
              href={`/enfant/serie/${id}`}
            >
              {current ? t('practice.next') : t('practice.finish')}
            </Link>

            {reread ? (
              <Link className="ol-button ol-button--block" href={reread}>
                {t('practice.reread')}
              </Link>
            ) : null}
          </section>
        </div>
      </ChildShell>
    );
  }

  // ------------------------------------------------------------ fin de série
  if (!current || session.ended_at) {
    /*
      LE SCORE VIENT DE LA BASE, pas de cette page.

      Il était compté ici, en TypeScript, sur la liste des exercices de la
      série — et la page de progression comptait autrement, sur `attempts`. Pour
      la même série, l'un disait « 2 bonnes réponses sur 2 » et l'autre
      « 3 questions répondues ». `child_metrics` compte par QUESTION, une fois,
      et les deux écrans lisent la même réponse (revue de la phase D, point 15).
    */
    const [avatar, metrics] = await Promise.all([
      getAvatarState(client, session.child_id),
      getChildMetrics(client, session.child_id, id),
    ]);

    /**
     * LES BADGES GAGNÉS PENDANT CETTE SÉRIE.
     *
     * Lus par leur date d'attribution, bornée au début de la série : c'est la
     * base qui attribue les badges (trigger sur `attempts`), et personne ne
     * les lui demande. L'écran ne fait que montrer ceux qui sont tombés
     * pendant qu'on travaillait — un badge gagné la semaine dernière n'est pas
     * une récompense d'aujourd'hui.
     */
    const { data: fresh } = await client
      .from('student_badges')
      .select('badge_code, awarded_at, badges(label, icon_name)')
      .eq('child_id', session.child_id)
      .gte('awarded_at', session.started_at)
      .order('awarded_at');

    const earned = (fresh ?? []).map((row) => {
      const badge = row.badges as { label: unknown; icon_name: string } | null;
      const label = badge?.label as Record<string, string> | null;
      return {
        code: row.badge_code,
        label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.badge_code,
        iconName: badge?.icon_name ?? '',
      };
    });

    const perfect = metrics.exercisesAttempted > 0 && metrics.solved === metrics.exercisesAttempted;

    return (
      <ChildShell t={t} tab="exercises" wide>
        <div className="ol-focus">
          <h1 className="ol-screen-title">{t('practice.done.title')}</h1>

          {/* LE MOMENT DE RÉCOMPENSE. Avant la revue de la phase D, cet écran
              était une phrase et deux boutons : l'élève finissait une série
              sans que rien ne le félicite. L'avatar est le même compagnon que
              sur l'accueil et dans le panneau de retour — trois présentations
              différentes auraient donné trois personnages. */}
          <section className="ol-reward">
            {/* L'AVATAR A SA PROPRE LIGNE, et sa propre phrase. Il disait
                « Série terminée » juste sous le titre « Série terminée » : deux
                fois la même chose, et l'avatar réduit à une légende. Il parle
                maintenant dans sa bulle, comme sur l'accueil — la même
                présentation pour le même personnage. */}
            <div className="ol-panel ol-panel--row">
              <Avatar choice={avatar.choice} shapes={avatar.shapes} size="medium" />
              <p className="ol-bubble">
                {t(perfect ? 'practice.done.perfect' : 'practice.done.praise')}
              </p>
            </div>

            {/* LE SCORE, DIT POSITIVEMENT. « 2 bonnes réponses sur 2 » est un
                constat ; « Tu as réussi 2 questions sur 2 » est un travail
                reconnu. Et jamais de pourcentage : un enfant qui lit « 50 % »
                n'apprend rien sur ce qu'il doit revoir. */}
            <p className="ol-reward__score">
              {t('practice.done.score', {
                correct: String(metrics.solved),
                total: String(metrics.exercisesAttempted),
              })}
            </p>

            {earned.length > 0 ? (
              <div className="ol-reward__badges">
                <h2 className="ol-section-label">{t('practice.done.badges')}</h2>
                <ul className="ol-badge-row">
                  {earned.map((badge) => (
                    <li className="ol-badge-chip ol-badge-chip--earned" key={badge.code}>
                      <BadgeIcon name={badge.iconName} />
                      <span className="ol-badge-chip__name">{badge.label}</span>
                    </li>
                  ))}
                </ul>
              </div>
            ) : null}

            {/*
              Fin d'un POSITIONNEMENT : on dit le score et on dit aussi ce qui ne
              se passe pas. Le niveau n'est pas changé — la règle qui traduirait
              un score en niveau suggéré n'est pas tranchée, et un enfant déplacé
              sur un critère inventé serait pire qu'un enfant non positionné.
            */}
            {session.kind === 'placement' ? (
              <p className="ol-prose">{t('practice.placement.done')}</p>
            ) : null}
          </section>

          {/* UN SEUL APLAT CORAIL : l'étape suivante. La série est close par la
              même action — un écran de fin qui laisse la série ouverte
              compterait encore le temps passé. */}
          {session.ended_at ? (
            <Link
              className="ol-button ol-button--accent ol-button--block ol-button--tall"
              href="/enfant/entrainement"
            >
              {t('practice.done.next')}
            </Link>
          ) : (
            <form action={endSessionAction}>
              <input name="session_id" type="hidden" value={id} />
              <input name="next" type="hidden" value="/enfant/entrainement" />
              <Submit block label={t('practice.done.next')} variant="accent" />
            </form>
          )}

          <Link className="ol-button ol-button--block" href="/enfant">
            {t('practice.done.home')}
          </Link>
        </div>
      </ChildShell>
    );
  }

  // Question encore en cours : il reste un essai. On annonce l'erreur, mais pas
  // l'explication — la donner ici rendrait le second essai sans objet.
  const stillTrying = f === 'wrong' && x === current.id && triesLeft > 0;
  const reread = rereadHref(current);

  return (
    <ChildShell t={t} tab="exercises" wide>
      <div className="ol-focus">
        <h1 className="ol-screen-title">{t('practice.title')}</h1>

        {/* L'avancement se VOIT, il ne se compte pas. « Question 2 sur 5 »
            reste là pour le lecteur d'écran et pour qui préfère les chiffres,
            mais une barre dit en un coup d'oeil combien il reste — ce qui est
            la question que se pose un enfant au milieu d'une série. */}
        <p className="ol-page-count">
          {t('practice.question.counter', {
            current: String(settledCount + 1),
            total: String(exercises.length),
          })}
        </p>
        <div aria-hidden="true" className="ol-progress">
          <div
            className="ol-progress__fill"
            style={{ inlineSize: `${Math.round((settledCount / exercises.length) * 100)}%` }}
          />
        </div>

        {/* `i` et non `e` : une question retirée n'est pas une erreur de
            l'enfant. Le message est neutre, et il arrive par la même zone
            `aria-live` pour être annoncé. */}
        <FormStatus errorKey={e} infoKey={i} t={t} />

        <Card>
          <p className="ol-prose ol-question">{current.prompt}</p>

          {/* Le lien vers le texte source est AU-DESSUS des réponses : il sert
              avant de répondre, pas après. Il reste au contour — le corail est
              réservé au bouton qui valide. */}
          {reread ? (
            <p className="ol-row">
              <Link className="ol-button" href={reread}>
                {t('practice.reread')}
              </Link>
            </p>
          ) : null}

          <form action={answerAction}>
            <input name="session_id" type="hidden" value={id} />
            <input name="exercise_id" type="hidden" value={current.id} />

            {stillTrying ? (
              <p aria-live="polite" className="ol-alert ol-alert--error">
                {t('practice.try.again', { count: String(triesLeft) })}
              </p>
            ) : null}

            <AnswerCards
              choices={current.choices}
              legend={t('practice.choose.answer')}
              name="choice_id"
            />

            {/* Le seul aplat corail de l'écran : c'est lui qui fait avancer. */}
            <Submit block label={t('practice.answer')} variant="accent" />
          </form>
        </Card>
      </div>

      {/*
        ARRÊTER EN COURS DE ROUTE MÈNE AU MÊME ÉCRAN DE FIN qu'une série menée
        jusqu'au bout. La recette du 11 novembre 2026 a relevé l'inverse :
        « Terminer » au milieu d'une série renvoyait sur « Mes progrès », sans
        récapitulatif ni félicitations. L'enfant qui s'arrête à la troisième
        question sur cinq a quand même travaillé trois questions, et il ne
        l'apprenait nulle part.

        La destination est donc CETTE page : la série fermée, `ended_at` est
        posée et le rendu suivant tombe dans la branche « fin de série ». Le
        score y vient de `child_metrics`, qui compte les questions RÉPONDUES —
        rien à recalculer pour une série écourtée.
      */}
      <nav className="ol-focus ol-row">
        <form action={endSessionAction}>
          <input name="session_id" type="hidden" value={id} />
          <input name="next" type="hidden" value={`/enfant/serie/${id}`} />
          <Submit label={t('practice.finish')} />
        </form>
      </nav>
    </ChildShell>
  );
}
