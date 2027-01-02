-- UN BADGE COMPTE DES QUESTIONS, COMME LES CHIFFRES DU PARENT (ADR 0101).
--
-- Les règles comptaient des ESSAIS : une question refaite dix fois donnait « Dix sur dix »,
-- « Sans filet » et « Français solide ». Et dix questions réussies, dont trois au second
-- essai, pouvaient ne pas donner « Français solide », parce que les trois essais ratés
-- pesaient.
--
-- `child_metrics` savait déjà ce qu'est une question réussie, et réussie sans aide. Cette
-- définition devient une fonction, et les badges la lisent aussi. Une seule, pas deux.
--
-- Aucun badge gagné n'est retiré : `award_badges` ne fait qu'ajouter.

create function public.child_question_results(
  p_child_id uuid,
  p_session_id uuid default null
)
returns table (
  exercise_id uuid,
  item_index integer,
  solved boolean,
  solved_first_try boolean,
  solved_without_hints boolean,
  hints integer,
  answered boolean,
  abandoned boolean,
  elapsed_ms bigint
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with premiere_serie as (
    -- LA PREMIÈRE SÉRIE où chaque question a reçu une réponse. Elle seule dit si la question
    -- a été trouvée « du premier coup » ou « sans aide » : après deux échecs, la bonne
    -- réponse est montrée, et la refaire juste le lendemain n'est plus la trouver.
    --
    -- Toujours sur tout l'historique, même quand une seule série est demandée.
    select distinct on (a.exercise_id, a.item_index)
           a.exercise_id, a.item_index, a.session_id
      from public.attempts as a
     where a.child_id = p_child_id
       and a.outcome = 'answered'
     order by a.exercise_id, a.item_index,
              coalesce(a.answered_at, a.started_at), a.attempt_no
  )
  -- UNE LIGNE PAR QUESTION. `solved` regarde toutes les séries : une question trouvée plus
  -- tard est trouvée.
  select a.exercise_id,
         a.item_index,
         bool_or(a.is_correct),
         bool_or(a.is_correct and a.attempt_no = 1 and a.session_id = p.session_id),
         bool_or(a.is_correct and a.hints_used = 0 and a.session_id = p.session_id),
         sum(a.hints_used)::integer,
         bool_or(a.outcome = 'answered'),
         bool_or(a.outcome = 'abandoned'),
         sum(coalesce(a.client_elapsed_ms, 0))::bigint
    from public.attempts as a
    left join premiere_serie as p
      on p.exercise_id = a.exercise_id and p.item_index = a.item_index
   where a.child_id = p_child_id
     and (p_session_id is null or a.session_id = p_session_id)
   group by a.exercise_id, a.item_index
$fn$;

comment on function public.child_question_results is
  'Interne. Une ligne par question répondue par l''enfant : réussie, du premier coup, sans aide. Ne vérifie PAS à qui est l''enfant : l''appelant le fait.';

revoke execute on function public.child_question_results(uuid, uuid) from public, anon, authenticated;

-- ============================================================ les deux lecteurs
-- Mêmes contrôles et même retour qu'avant : seul le calcul des questions est parti.
CREATE OR REPLACE FUNCTION public.child_metrics(p_child_id uuid, p_session_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    select * from public.child_question_results(p_child_id, p_session_id)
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
$function$;

CREATE OR REPLACE FUNCTION public.badge_rule_is_met(p_child_id uuid, p_rule jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_type text := p_rule ->> 'type';
  v_count integer;
  v_answered integer;
  v_correct integer;
  v_timezone text;
begin
  if p_rule is null then
    return false;
  end if;

  -- DES QUESTIONS, comme sur l'écran du parent, et pas des essais : refaire dix fois la
  -- même n'est pas en réussir dix.
  --
  -- La règle tourne à CHAQUE réponse. Le premier test ne fait que compter des lignes : il y
  -- a toujours au moins autant d'essais que de questions, donc un enfant qui n'a pas assez
  -- d'essais n'a pas assez de questions, et le calcul complet n'est pas lancé.
  if v_type = 'correct_answers' then
    if (select count(*) from public.attempts as a
         where a.child_id = p_child_id and a.is_correct) < (p_rule ->> 'count')::integer then
      return false;
    end if;

    select count(*) filter (
             where case
                     when coalesce((p_rule ->> 'without_hints')::boolean, false)
                       then q.solved_without_hints
                     else q.solved
                   end)
      into v_count
      from public.child_question_results(p_child_id) as q
      join public.exercises as e on e.id = q.exercise_id
     where p_rule ->> 'subject_code' is null or e.subject_code = p_rule ->> 'subject_code';

    return v_count >= (p_rule ->> 'count')::integer;
  end if;

  if v_type = 'streak_days' then
    select coalesce(p.timezone, 'Europe/Paris')
      into v_timezone
      from public.children as c
      join public.parents as p on p.id = c.parent_id
     where c.id = p_child_id;

    with jours as (
      select distinct (a.answered_at at time zone coalesce(v_timezone, 'Europe/Paris'))::date as jour
        from public.attempts as a
       where a.child_id = p_child_id
         and a.answered_at is not null
    ),
    series as (
      select jour,
             -- Jours consécutifs : la différence entre la date et son rang est
             -- constante à l'intérieur d'une même série.
             jour - (row_number() over (order by jour))::integer as groupe
        from jours
    )
    select max(longueur)
      into v_count
      from (select count(*) as longueur from series group by groupe) as s;

    return coalesce(v_count, 0) >= (p_rule ->> 'count')::integer;
  end if;

  -- La part des questions RÉPONDUES qui sont réussies. Un second essai juste est une
  -- question réussie.
  if v_type = 'subject_mastery' then
    if (select count(*) from public.attempts as a
         where a.child_id = p_child_id and a.outcome = 'answered')
       < (p_rule ->> 'min_answers')::integer then
      return false;
    end if;

    select count(*), count(*) filter (where q.solved)
      into v_answered, v_correct
      from public.child_question_results(p_child_id) as q
      join public.exercises as e on e.id = q.exercise_id
     where e.subject_code = p_rule ->> 'subject_code'
       and q.answered;

    if v_answered < (p_rule ->> 'min_answers')::integer then
      return false;
    end if;

    return (v_correct * 100) >= (p_rule ->> 'threshold_pct')::integer * v_answered;
  end if;

  return false;
end;
$function$;

comment on function public.badge_rule_is_met is
  'Interne. Dit si la règle d''un badge est remplie. Compte des QUESTIONS, avec la définition de child_question_results ; les jours se comptent dans le fuseau de la famille.';
