-- LA SÉRIE SE LIT PAR UNE FONCTION, ET PLUS PAR TROIS CLIENTS.
--
-- Jusqu'ici, `attempt_session_state` rendait des FAITS — essais, réussite,
-- saut, plafond — et chaque client en tirait les mêmes CONCLUSIONS, de son
-- côté :
--
--   1. quelles questions la série pose, selon son `kind` : un `placement` ne
--      pose que des `positioning` ; une série rattachée à un texte ne pose que
--      les `comprehension` de ce texte ; sinon `reformulation` et
--      `comprehension` ;
--   2. si une question est RÉGLÉE : bonne réponse, OU question sautée, OU
--      essais épuisés ;
--   3. laquelle est EN COURS : la première non réglée, dans l'ordre de la base.
--
-- Le web l'avait écrit dans le rendu de `app/enfant/serie/[id]/page.tsx`, iOS
-- dans `PracticeSeries.swift`. Android allait l'écrire une troisième fois. Trois
-- écritures d'une même règle, ce sont trois comportements le jour où l'une
-- change : la personne qui modifie le plafond d'essais ne relira pas les deux
-- autres, parce qu'elle ne saura pas qu'elles existent.
--
-- Les données étaient déjà là. C'est la conclusion qui manquait.
--
-- CE QUE CETTE FONCTION AJOUTE À `attempt_session_state`, ET POURQUOI ELLE NE
-- LA REMPLACE PAS : l'état brut reste utile (il ne lit aucun contenu, donc il
-- répond même quand tout le catalogue est dépublié), et il est déjà appelé
-- après chaque réponse. Celle-ci est la vue COMPLÈTE d'un lecteur d'exercice :
-- la liste ordonnée des questions publiées, leur état, et celle qui est en
-- cours.
--
-- LA FENÊTRE DE PUBLICATION SE LIT AVEC `now()`, ET C'EST VOULU.
--
-- La règle 3 du projet dit « jamais `now()` dans la logique métier » et impose
-- `app_now(parent_id)`. Elle porte sur le temps de la FAMILLE : séries, badges,
-- expiration d'abonnement — ce qu'un compte de test doit pouvoir simuler. La
-- publication d'un contenu est un autre temps : celui d'Aïda. `publish_at`
-- dit à quelle heure un exercice paraît, et un compte de test décalé d'un jour
-- ne doit pas faire sortir un contenu avant cette heure-là.
--
-- Les trois endroits qui lisent déjà cette fenêtre disent la même chose : les
-- politiques RLS (`publish_at is null or publish_at <= now()`), le commentaire
-- de `PUBLISH_WINDOW` dans `apps/web/lib/content.ts`, et la passerelle iOS.
-- Prendre `app_now` ici aurait rendu cette fonction PLUS permissive que la RLS
-- qu'elle contourne — un `security definer` qui s'autorise ce que la table
-- refuse. Aucun autre temps n'entre dans cette fonction.
--
-- ELLE NE REND JAMAIS `correct_choice_id`. La bonne réponse ne se demande qu'à
-- `settled_exercise_answer`, et seulement sur une question DÉJÀ réglée dans
-- cette série-là. Cette fonction rend le contenu que les clients lisent déjà
-- (consigne, choix, explication) ; elle n'ouvre aucune porte nouvelle.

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
           row_number() over (order by e.created_at, e.id) as position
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
