-- « CE QUI RESTE À REVOIR », CALCULÉ EN BASE.
--
-- Défaut relevé à la recette manuelle du 11 novembre 2026 (n° 13). Après une
-- séance où une question avait été manquée deux fois de suite — sa réponse
-- RÉVÉLÉE, donc — l'écran de progrès annonçait « Questions répondues 5 ·
-- Bonnes réponses 5 · Bonnes réponses sans aide 5 ». Les nombres sont
-- cohérents entre eux : ils comptent le MEILLEUR résultat par question, et
-- c'est le bon choix pour un enfant — on ne lui reproche pas éternellement une
-- erreur qu'il a corrigée.
--
-- Mais ces nombres-là ne peuvent alors JAMAIS montrer ce qui a coincé. Et
-- c'est précisément ce que le site public promet au parent. Il manquait donc
-- non pas un autre comptage, mais une autre QUESTION : « lesquelles ont
-- résisté ? »
--
-- LES CHIFFRES EXISTANTS NE BOUGENT PAS. `child_metrics` est inchangée, et
-- cette fonction ne compte rien : elle NOMME. C'est une liste de questions, pas
-- un quatrième nombre à côté des trois autres.
--
-- LA RÈGLE : une question est à revoir si, dans la PREMIÈRE série où elle a
-- été posée, elle n'a pas été trouvée du premier coup. La première série, et
-- non la dernière : une question refaite juste dans une série suivante l'a été
-- APRÈS qu'on lui a donné la réponse (`settled_exercise_answer`), ce qui ne
-- prouve rien. C'est le même raisonnement que `solved_first_try`, et c'est
-- volontairement la même définition — deux règles voisines finiraient par
-- diverger.
--
-- CE QUI EST EXCLU : les exercices qui ne sont plus publiés. Proposer à un
-- enfant de revoir une question retirée le mènerait dans une impasse — celle-là
-- même que le n° 1 vient de corriger.
--
-- AUCUN JUGEMENT DANS LA RÉPONSE : ni score, ni pourcentage, ni « échec ». La
-- fonction rend des questions et la matière dont elles viennent. L'écran dira
-- « à revoir », qui est une invitation, pas un bulletin.

create or replace function public.child_to_review(
  p_child_id uuid,
  p_limit integer default 10
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_result jsonb;
  v_limit integer := least(greatest(coalesce(p_limit, 10), 1), 50);
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  with toutes as (
    select a.*
      from public.attempts as a
     where a.child_id = p_child_id
  ),
  -- LA PREMIÈRE SÉRIE où chaque question a reçu une réponse. Même définition
  -- que dans `child_metrics` : les deux écrans doivent raconter la même chose.
  premiere_serie as (
    select distinct on (t.exercise_id, t.item_index)
           t.exercise_id,
           t.item_index,
           t.session_id,
           coalesce(t.answered_at, t.started_at) as vue_le
      from toutes as t
     where t.outcome = 'answered'
     order by t.exercise_id, t.item_index,
              coalesce(t.answered_at, t.started_at), t.attempt_no
  ),
  questions as (
    select t.exercise_id,
           t.item_index,
           max(p.vue_le) as vue_le,
           bool_or(t.is_correct and t.attempt_no = 1 and t.session_id = p.session_id)
             as solved_first_try
      from toutes as t
      join premiere_serie as p
        on p.exercise_id = t.exercise_id
       and p.item_index = t.item_index
     group by t.exercise_id, t.item_index
  )
  select jsonb_agg(ligne order by ligne ->> 'last_seen_at' desc)
    into v_result
    from (
      select jsonb_build_object(
               'exercise_id', q.exercise_id,
               'subject_code', e.subject_code,
               'type', e.type,
               -- La consigne française, pour que l'écran puisse nommer la
               -- question sans refaire une requête par ligne.
               'prompt', e.content #>> '{fr,prompt}',
               'last_seen_at', q.vue_le
             ) as ligne
        from questions as q
        join public.exercises as e on e.id = q.exercise_id
       where not q.solved_first_try
         and e.status = 'published'
         and (e.publish_at is null or e.publish_at <= now())
       order by q.vue_le desc
       limit v_limit
    ) as lignes;

  return coalesce(v_result, '[]'::jsonb);
end;
$fn$;

comment on function public.child_to_review is
  'Les questions qui ont résisté à un enfant du compte appelant : non trouvées du premier coup dans la première série où elles ont été posées. Ne compte rien — les chiffres restent ceux de child_metrics.';

revoke execute on function public.child_to_review(uuid, integer) from public, anon;
grant execute on function public.child_to_review(uuid, integer) to authenticated;
