-- Deux corrections de l'audit de la phase 2.
--
-- 1. `has_active_access` redevient INTERNE.
-- 2. Les séries de jours se comptent dans le fuseau de la FAMILLE.

-- ------------------------------------------------- 1. accès interne
-- La fonction était exécutable par `authenticated`. Elle n'a pourtant aucun
-- contrôle d'appelant : n'importe quel parent pouvait demander l'état d'accès
-- d'un autre compte en devinant son identifiant. Rien de dramatique — c'est un
-- booléen — mais c'est une fuite gratuite, et elle aurait grandi avec la
-- fonction.
--
-- L'application n'en a pas besoin : elle passe par `access_state`, qui vérifie
-- déjà que l'appelant est bien le compte concerné. Les fonctions internes
-- (`record_attempt`, `start_attempt_session`) l'appellent en SECURITY DEFINER,
-- donc sans privilège client.
revoke execute on function public.has_active_access(uuid) from public, anon, authenticated;

comment on function public.has_active_access is
  'Droit d''accès d''un compte. INTERNE : les clients passent par access_state, qui vérifie l''appelant.';

-- --------------------------------- 2. séries de jours à l'heure de la famille
-- Les dates étaient découpées en UTC. Pour une famille à Paris, une réponse
-- donnée à 00 h 30 comptait pour la veille, et une série de trois jours pouvait
-- se briser sans raison visible — ou se fabriquer toute seule en répondant à
-- 23 h 50 puis à 00 h 10.
--
-- Le fuseau est celui du parent (colonne `parents.timezone`, Europe/Paris par
-- défaut), le même qui décide déjà des heures calmes des notifications.
create or replace function public.badge_rule_is_met(p_child_id uuid, p_rule jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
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

  if v_type = 'correct_answers' then
    select count(*)
      into v_count
      from public.attempts as a
      join public.exercises as e on e.id = a.exercise_id
     where a.child_id = p_child_id
       and a.is_correct
       and (coalesce((p_rule ->> 'without_hints')::boolean, false) = false or a.hints_used = 0)
       and (p_rule ->> 'subject_code' is null or e.subject_code = p_rule ->> 'subject_code');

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

  if v_type = 'subject_mastery' then
    select count(*), count(*) filter (where a.is_correct)
      into v_answered, v_correct
      from public.attempts as a
      join public.exercises as e on e.id = a.exercise_id
     where a.child_id = p_child_id
       and e.subject_code = p_rule ->> 'subject_code'
       and a.outcome = 'answered';

    if v_answered < (p_rule ->> 'min_answers')::integer then
      return false;
    end if;

    return (v_correct * 100) >= (p_rule ->> 'threshold_pct')::integer * v_answered;
  end if;

  return false;
end;
$fn$;

revoke execute on function public.badge_rule_is_met(uuid, jsonb) from public, anon, authenticated;

comment on function public.badge_rule_is_met is
  'Évalue une règle de badge. Les séries de jours se comptent dans le fuseau de la famille, pas en UTC.';
