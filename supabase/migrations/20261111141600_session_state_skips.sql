-- L'ÉTAT D'UNE SÉRIE COMPTE LES RÉPONSES, PAS LES LIGNES.
--
-- Suite du point 4 de l'audit de la PR 26. Il nommait deux fonctions —
-- `record_attempt` et `settled_exercise_answer` — et la règle qu'il pose vaut
-- pour une troisième : `attempt_session_state` comptait elle aussi TOUTES les
-- lignes comme des essais, saut compris.
--
-- Aujourd'hui, rien ne se voit : on ne saute qu'un exercice dépublié, et
-- `lib/content.ts` le retire déjà de la série. Mais laisser ce comptage-là
-- différent des deux autres, c'est garder une troisième vérité sur la même
-- question — « combien d'essais sur cette question ? » — et la prochaine
-- personne qui sautera une question publiée trouvera l'écran qui dit « il te
-- reste 1 essai » après une seule réponse.
--
-- `skipped` est ajouté à chaque question : une question sautée est RÉGLÉE, et
-- l'écran doit passer à la suivante au lieu de la reposer.

create or replace function public.attempt_session_state(p_session_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_ended_at timestamptz;
  v_items jsonb;
begin
  select c.parent_id, s.ended_at
    into v_parent_id, v_ended_at
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'exercise_id', x.exercise_id,
           'item_index', x.item_index,
           'tries', x.tries,
           'correct', x.correct,
           'skipped', x.skipped
         )), '[]'::jsonb)
    into v_items
    from (
      select a.exercise_id,
             a.item_index,
             -- Les ESSAIS sont les réponses. Un saut n'en est pas un.
             count(*) filter (where a.outcome = 'answered')::int as tries,
             bool_or(a.is_correct) as correct,
             bool_or(a.outcome = 'skipped') as skipped
        from public.attempts as a
       where a.session_id = p_session_id
       group by a.exercise_id, a.item_index
    ) as x;

  return jsonb_build_object(
    'ended', v_ended_at is not null,
    'max_tries', public.app_setting_int('attempts_max_tries_per_item', 2),
    'show_timer', public.app_setting_bool('attempts_show_timer_to_child', false),
    'items', v_items
  );
end;
$fn$;

comment on function public.attempt_session_state is
  'État de jeu d''une série : RÉPONSES et réussite par question, et si la question a été sautée. Jamais les réponses elles-mêmes.';

revoke execute on function public.attempt_session_state(uuid) from public, anon, authenticated;
grant execute on function public.attempt_session_state(uuid) to authenticated;
