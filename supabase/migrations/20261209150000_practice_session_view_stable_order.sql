-- L'ORDRE DES QUESTIONS NE SE TIRE PLUS AU SORT.
--
-- `practice_session_view` ordonnait les questions par `(created_at, id)`.
-- `id` est un `gen_random_uuid()`, donc le départage est un tirage : deux
-- questions insérées dans la MÊME transaction partagent leur `created_at` à la
-- microseconde près, et c'est alors le hasard qui décide laquelle est la
-- question 1.
--
-- CE N'EST PAS UN DÉFAUT DE TEST. `content_import` écrit un lot entier en un
-- seul appel : tous les exercices d'un import d'Aïda partagent leur
-- `created_at`. L'ordre dans lequel l'élève voit les questions d'une série
-- était donc, pour de vrai, l'ordre de uuids aléatoires — et non celui du
-- fichier qu'Aïda a déposé.
--
-- Ce que l'ancien chemin faisait, et pourquoi personne ne l'avait vu :
-- `apps/web/lib/content.ts` triait par `created_at` SANS départage, et
-- Postgres rendait alors les lignes dans leur ordre physique, c'est-à-dire
-- l'ordre d'insertion. L'ordre voulu tenait par accident. En posant un
-- départage explicite, PR G a remplacé l'accident par un tirage : la CI du
-- 2026-12-09 (exécution 48258593405) a vu l'épreuve `14b` échouer là où la
-- même arborescence passait une heure plus tôt.
--
-- LE DÉPARTAGE EST DÉSORMAIS `code`, ET C'EST UN CHOIX ÉDITORIAL.
--
-- `exercises.code` existe depuis `20261111141200_import_by_stable_key.sql` :
-- c'est la clé stable d'un exercice, celle qu'Aïda écrit dans son fichier
-- d'import et qui ne change plus. À `created_at` égal, l'ordre suit donc une
-- valeur QU'ELLE CHOISIT et qu'elle peut relire, au lieu d'un identifiant que
-- personne ne voit. `id` reste en dernier recours : `code` est unique, donc il
-- ne sert jamais — il est là pour que l'ordre reste total si la contrainte
-- d'unicité disparaissait un jour.
--
-- CE QUE CETTE MIGRATION NE DÉCIDE PAS. Un ordre VOULU par Aïda, qu'elle
-- rangerait à la main dans l'admin, serait une colonne de position et un écran
-- pour la remplir. C'est une décision de produit, pas une réparation : elle
-- lui revient. Ici, on remplace un tirage par une règle lisible, rien de plus.
--
-- Une migration appliquée ne se modifie jamais : `20261209120000` est déjà
-- passée sur la Recette (exécution 48258369687). Celle-ci la remplace par
-- `create or replace`, et ne change QUE la ligne de tri.

create or replace function public.practice_session_view(p_session_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_session public.attempt_sessions%rowtype;
  v_max_tries integer;
  v_types public.exercise_type[];
  v_items jsonb;
  v_current uuid;
  v_settled integer;
  v_total integer;
begin
  -- LA MÊME PORTE QUE `attempt_session_state`, et le même code d'erreur : une
  -- série devinée ne doit pas se distinguer d'une série inexistante.
  select s.* into v_session
    from public.attempt_sessions as s
   where s.id = p_session_id;

  select c.parent_id into v_parent_id
    from public.children as c
   where c.id = v_session.child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  /*
    LE FILTRE DE TYPE — la première des trois conclusions.

    Un positionnement qui servirait les questions d'entraînement ne
    positionnerait rien ; et une question de compréhension détachée de son
    texte arriverait sans le passage à lire.
  */
  v_types := case
    when v_session.kind = 'placement' then array['positioning']::public.exercise_type[]
    when v_session.text_id is not null then array['comprehension']::public.exercise_type[]
    else array['reformulation', 'comprehension']::public.exercise_type[]
  end;

  with questions as (
    select e.id,
           e.type,
           e.subject_code,
           e.text_id,
           e.content,
           t.slug as text_slug,
           row_number() over (order by e.created_at, e.code, e.id) as position
      from public.exercises as e
      left join public.texts as t on t.id = e.text_id
     where e.status = 'published'
       and (e.publish_at is null or e.publish_at <= now())
       and e.level_code = v_session.level_code
       and e.type = any (v_types)
       and (v_session.subject_code is null or e.subject_code = v_session.subject_code)
       and (v_session.text_id is null or e.text_id = v_session.text_id)
  ),
  state as (
    select a.exercise_id,
           -- Les ESSAIS sont les réponses : un saut n'en est pas un. Même
           -- comptage que `record_attempt` et `attempt_session_state`, parce
           -- qu'une troisième vérité sur « combien d'essais » serait une de
           -- trop.
           count(*) filter (where a.outcome = 'answered')::int as tries,
           bool_or(a.is_correct) as correct,
           bool_or(a.outcome = 'skipped') as skipped
      from public.attempts as a
     where a.session_id = p_session_id
     group by a.exercise_id
  ),
  merged as (
    select q.id,
           q.position,
           q.type,
           q.subject_code,
           q.text_id,
           q.text_slug,
           q.content,
           coalesce(s.tries, 0) as tries,
           coalesce(s.correct, false) as correct,
           coalesce(s.skipped, false) as skipped,
           -- LA DEUXIÈME CONCLUSION. Sautée vaut réglée : on l'a écartée, on
           -- ne la repose pas.
           coalesce(s.correct, false)
             or coalesce(s.skipped, false)
             or coalesce(s.tries, 0) >= v_max_tries as settled
      from questions as q
      left join state as s on s.exercise_id = q.id
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           -- LA QUESTION EST RENDUE DANS LA FORME QUE LES CLIENTS SAVENT
           -- DÉJÀ LIRE : les mêmes noms de champs que la table, et la
           -- jointure du texte sous la forme d'un objet `texts`. Les deux
           -- décodeurs qui existent (`localizeExercise` sur le web,
           -- `ExerciseRow` sur iOS) marchent alors sans traduction de plus —
           -- et une couche de traduction, c'est un endroit où divergent.
           'id', m.id,
           'position', m.position,
           'type', m.type,
           'subject_code', m.subject_code,
           'text_id', m.text_id,
           'texts', case
                      when m.text_slug is null then null
                      else jsonb_build_object('slug', m.text_slug)
                    end,
           'content', m.content,
           'tries', m.tries,
           'correct', m.correct,
           'skipped', m.skipped,
           'settled', m.settled
         ) order by m.position), '[]'::jsonb),
         count(*) filter (where m.settled)::int,
         count(*)::int,
         -- LA TROISIÈME CONCLUSION : la première non réglée, dans l'ordre de la
         -- base. Une série close n'a plus de question en cours, même s'il
         -- restait des questions à poser : c'est l'enfant qui a arrêté.
         (select m2.id
            from merged as m2
           where not m2.settled
             and v_session.ended_at is null
           order by m2.position
           limit 1)
    into v_items, v_settled, v_total, v_current
    from merged as m;

  return jsonb_build_object(
    'session', jsonb_build_object(
      'id', v_session.id,
      'child_id', v_session.child_id,
      'kind', v_session.kind,
      'subject_code', v_session.subject_code,
      'level_code', v_session.level_code,
      'text_id', v_session.text_id,
      'started_at', v_session.started_at,
      'ended_at', v_session.ended_at
    ),
    'ended', v_session.ended_at is not null,
    'max_tries', v_max_tries,
    'show_timer', public.app_setting_bool('attempts_show_timer_to_child', false),
    'items', v_items,
    'settled_count', v_settled,
    'total', v_total,
    'current_exercise_id', v_current
  );
end;
$fn$;

comment on function public.practice_session_view is
  'Vue complète d''une série : les questions publiées qu''elle pose (filtrées par son kind), leur état, et celle qui est en cours. La conclusion vit ici, plus dans chaque client.';

revoke execute on function public.practice_session_view(uuid) from public, anon, authenticated;
grant execute on function public.practice_session_view(uuid) to authenticated;
