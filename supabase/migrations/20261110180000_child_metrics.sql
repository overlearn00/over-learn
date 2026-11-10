-- LES CHIFFRES D'UN ENFANT, DÉFINIS UNE SEULE FOIS.
--
-- DÉFAUT RELEVÉ À LA REVUE DE LA PHASE D, point 15. Pour une seule série de
-- deux questions (la première ratée puis réussie, la seconde réussie du
-- premier coup), deux écrans annonçaient deux choses :
--
--   * fin de série   : « 2 bonnes réponses sur 2 » ;
--   * Mes progrès    : « Questions répondues 3 · Bonnes réponses 2 ».
--
-- Les deux avaient raison, et c'est bien le problème : ils ne comptaient pas la
-- même chose. L'écran de fin comptait des QUESTIONS, en TypeScript, à partir de
-- la liste des exercices de la série. `child_progress` comptait des LIGNES de
-- `attempts` — une par essai —, donc trois. Un enfant qui lit « 3 questions
-- répondues » après en avoir vu deux apprend que l'application compte mal ; un
-- parent, que les chiffres ne veulent rien dire.
--
-- UNE SEULE DÉFINITION, EN SQL, et toutes les vues en dérivent.
--
-- L'unité est la QUESTION, c'est-à-dire le couple (exercice, index d'item), et
-- jamais l'essai. C'est l'unité dont parlent les écrans et les parents : « il a
-- fait dix questions », pas « il a produit quatorze tentatives ». Les essais,
-- eux, restent dans `attempts` : rien n'est perdu, et `solved_first_try` les
-- lit justement pour dire ce que la réussite a coûté.
--
-- CE QUE LA FONCTION REND, et pourquoi chaque nombre existe :
--   exercises_attempted   questions commencées (distinctes)
--   solved                questions trouvées, au bout du compte
--   solved_first_try      questions trouvées du premier coup
--   solved_without_hints  questions trouvées sans aucun indice
--   hints_used            indices consultés, en tout
--   abandoned             questions abandonnées
--   minutes_spent         temps ANNONCÉ par le navigateur, donc indicatif
--   by_subject            les deux premiers, par matière, pour les barres
--
-- POURQUOI PAS DE POURCENTAGE : un enfant qui lit « 50 % » n'apprend rien sur
-- ce qu'il doit revoir. Les écrans affichent des nombres, et c'est une décision
-- de produit — la base n'a donc pas à en calculer.
--
-- `p_session_id` restreint le calcul à UNE série : c'est ce dont l'écran de fin
-- a besoin, avec exactement la même arithmétique que la page de progression.
-- Sans lui, tout l'historique de l'enfant.
--
-- Aucun `now()` : rien ici ne dépend de l'heure.

create or replace function public.child_metrics(
  p_child_id uuid,
  p_session_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_session_child uuid;
  v_result jsonb;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  -- Une série demandée doit bien être celle de CET enfant : sinon le même
  -- appel servirait à compter la série d'un enfant d'une autre famille en
  -- passant par un profil qu'on possède.
  if p_session_id is not null then
    select child_id into v_session_child
      from public.attempt_sessions where id = p_session_id;

    if v_session_child is null or v_session_child is distinct from p_child_id then
      raise exception 'Série de tentatives inconnue ou hors de ce profil.'
        using errcode = 'OL010';
    end if;
  end if;

  with questions as (
    -- UNE LIGNE PAR QUESTION, et c'est tout le correctif : l'agrégat se fait
    -- ici, avant de compter quoi que ce soit.
    select a.exercise_id,
           a.item_index,
           bool_or(a.is_correct) as solved,
           bool_or(a.is_correct and a.attempt_no = 1) as solved_first_try,
           bool_or(a.is_correct and a.hints_used = 0) as solved_without_hints,
           sum(a.hints_used)::integer as hints,
           bool_or(a.outcome = 'answered') as answered,
           bool_or(a.outcome = 'abandoned') as abandoned,
           sum(coalesce(a.client_elapsed_ms, 0))::bigint as elapsed_ms
      from public.attempts as a
     where a.child_id = p_child_id
       and (p_session_id is null or a.session_id = p_session_id)
     group by a.exercise_id, a.item_index
  ),
  par_matiere as (
    select e.subject_code,
           jsonb_build_object(
             'attempted', count(*) filter (where q.answered),
             'solved', count(*) filter (where q.solved)
           ) as stats
      from questions as q
      join public.exercises as e on e.id = q.exercise_id
     group by e.subject_code
  )
  select jsonb_build_object(
           'exercises_attempted', count(*) filter (where answered),
           'solved', count(*) filter (where solved),
           'solved_first_try', count(*) filter (where solved_first_try),
           'solved_without_hints', count(*) filter (where solved_without_hints),
           'hints_used', coalesce(sum(hints), 0),
           'abandoned', count(*) filter (where abandoned),
           'minutes_spent', round(coalesce(sum(elapsed_ms), 0) / 60000.0, 1),
           'by_subject', coalesce(
             (select jsonb_object_agg(subject_code, stats) from par_matiere),
             '{}'::jsonb)
         )
    into v_result
    from questions;

  return coalesce(v_result, '{}'::jsonb);
end;
$fn$;

comment on function public.child_metrics is
  'Les chiffres d''un enfant du compte appelant, comptés PAR QUESTION et non par essai. Source unique de l''écran de fin de série, de la progression de l''élève et du suivi parental. Restreignable à une série.';

revoke execute on function public.child_metrics(uuid, uuid) from public, anon, authenticated;
grant execute on function public.child_metrics(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- `child_progress` NE COMPTE PLUS RIEN : elle délègue.
--
-- C'est elle que lit le suivi parental. La laisser compter des lignes de
-- `attempts` pendant que l'élève voit des questions, c'était garder les deux
-- chiffres contradictoires — simplement sur deux écrans qui ne se croisent
-- jamais. Elle garde ses clés de premier niveau (`answered`, `correct`,
-- `without_hints`), qui sont le vocabulaire du suivi parental, mais leur valeur
-- vient maintenant de `child_metrics` : une seule arithmétique, et un seul
-- endroit à corriger. `by_subject` est passé tel quel, donc avec les clés de
-- `child_metrics` (`attempted`, `solved`).
--
-- Les trois écrans du produit appellent `child_metrics` directement. Cette
-- fonction reste parce qu'elle est la porte du suivi parental côté base — un
-- client mobile, demain, ne doit pas pouvoir appeler l'ancienne version et
-- retomber sur les anciens chiffres.
create or replace function public.child_progress(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_metrics jsonb;
begin
  -- Le contrôle de filiation est fait par `child_metrics`, qui lève OL010.
  v_metrics := public.child_metrics(p_child_id);

  return jsonb_build_object(
    'answered', coalesce(v_metrics -> 'exercises_attempted', '0'::jsonb),
    'correct', coalesce(v_metrics -> 'solved', '0'::jsonb),
    'without_hints', coalesce(v_metrics -> 'solved_without_hints', '0'::jsonb),
    'abandoned', coalesce(v_metrics -> 'abandoned', '0'::jsonb),
    'minutes_spent', coalesce(v_metrics -> 'minutes_spent', '0'::jsonb),
    'by_subject', coalesce(v_metrics -> 'by_subject', '{}'::jsonb)
  );
end;
$fn$;

comment on function public.child_progress is
  'Progression agrégée d''un enfant du compte appelant, pour le suivi parental. Délègue à child_metrics : les chiffres ne sont définis qu''une fois.';

revoke execute on function public.child_progress(uuid) from public, anon, authenticated;
grant execute on function public.child_progress(uuid) to authenticated;
