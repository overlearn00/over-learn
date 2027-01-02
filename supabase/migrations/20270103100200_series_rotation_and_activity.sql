-- LA SÉRIE : ORDRE QUI TOURNE, LECTURE COMPTÉE, RÉPONSE JAMAIS PERDUE (ADR 0101, audit du lot 2).
--
-- 1. En entraînement, les questions jamais répondues passent d'abord, puis les plus
--    anciennement répondues. L'ordre était fixe : les dernières n'arrivaient jamais.
-- 2. L'exercice du jour est fait quand toutes ses questions sont réglées, « Terminer »
--    touché ou non.
-- 3. Une page tournée dans le texte de la série compte comme activité : la série ne se ferme
--    plus pendant la lecture.
-- 4. Renvoyer une question déjà réussie rend le résultat existant ; un temps impossible ne
--    fait plus refuser la réponse.
--
-- `now()` n'est ici que dans les deux usages des fonctions d'origine : la fenêtre de
-- publication, qui est globale, et l'entretien des séries abandonnées.

create function public.session_questions(p_session_id uuid)
returns table (
  id uuid,
  rang bigint,
  tries integer,
  correct boolean,
  skipped boolean,
  settled boolean
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with serie as (
    select s.*,
           -- LE FILTRE DE TYPE. Un positionnement qui servirait les questions
           -- d'entraînement ne positionnerait rien ; une question de compréhension sans son
           -- texte arriverait sans le passage à lire.
           case
             when s.kind = 'placement' then array['positioning']::public.exercise_type[]
             when s.text_id is not null then array['comprehension']::public.exercise_type[]
             else array['reformulation', 'comprehension']::public.exercise_type[]
           end as types
      from public.attempt_sessions as s
     where s.id = p_session_id
  ),
  -- Quand l'enfant a-t-il répondu à chaque question pour la dernière fois, AVANT cette
  -- série ? Ce qui se passe depuis son début n'entre pas, ici ou sur un autre appareil :
  -- l'ordre ne bouge donc jamais pendant qu'on répond, ni quand on reprend.
  --
  -- Seulement en entraînement libre : les questions d'un texte suivent le récit, et un
  -- positionnement doit poser la même suite à tout le monde.
  avant as (
    select a.exercise_id, max(a.answered_at) as last_answered_at
      from serie as s
      join public.attempts as a on a.child_id = s.child_id
     where s.kind = 'practice'
       and s.text_id is null
       and a.session_id <> s.id
       and a.outcome = 'answered'
       and a.answered_at < s.started_at
     group by a.exercise_id
  ),
  etat as (
    select a.exercise_id,
           -- Les ESSAIS sont les réponses : un saut n'en est pas un. Même comptage que
           -- `record_attempt` et `attempt_session_state`.
           count(*) filter (where a.outcome = 'answered')::integer as tries,
           bool_or(a.is_correct) as correct,
           bool_or(a.outcome = 'skipped') as skipped
      from public.attempts as a
     where a.session_id = p_session_id
     group by a.exercise_id
  )
  select e.id,
         -- À égalité, `code` avant `id` : l'ordre éditorial, et non celui du tirage des uuid.
         row_number() over (
           order by v.last_answered_at asc nulls first, e.created_at, e.code, e.id
         ),
         coalesce(t.tries, 0),
         coalesce(t.correct, false),
         coalesce(t.skipped, false),
         -- Sautée vaut réglée : on l'a écartée, on ne la repose pas.
         coalesce(t.correct, false)
           or coalesce(t.skipped, false)
           or coalesce(t.tries, 0) >= public.app_setting_int('attempts_max_tries_per_item', 2)
    from serie as s
    join public.exercises as e
      on e.level_code = s.level_code
     and e.type = any (s.types)
     and (s.subject_code is null or e.subject_code = s.subject_code)
     and (s.text_id is null or e.text_id = s.text_id)
    left join avant as v on v.exercise_id = e.id
    left join etat as t on t.exercise_id = e.id
   where e.status = 'published'
     and (e.publish_at is null or e.publish_at <= now())
$fn$;

comment on function public.session_questions is
  'Interne. Les questions d''une série, dans l''ordre où elles se posent, et lesquelles sont réglées. Ne vérifie PAS à qui est la série : l''appelant le fait.';

revoke execute on function public.session_questions(uuid) from public, anon, authenticated;

-- ================================================== la série, lue par l'enfant
CREATE OR REPLACE FUNCTION public.practice_session_view(p_session_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_parent_id uuid;
  v_session public.attempt_sessions%rowtype;
  v_max_tries integer;
  v_items jsonb;
  v_current uuid;
  v_settled integer;
  v_total integer;
  v_open boolean;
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

  -- Une série EN COURS pose des questions : elle demande un accès ouvert. Une série
  -- TERMINÉE raconte ce que l'enfant a fait, et cela reste à lui : on rend alors les
  -- seules questions qu'il a vues.
  v_open := public.has_active_access(v_parent_id) or public.session_can_finish(p_session_id);
  if not v_open and v_session.ended_at is null then
    raise exception 'Abonnement nécessaire pour continuer les exercices.' using errcode = 'OL020';
  end if;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  -- Quelles questions, dans quel ordre, lesquelles sont réglées : `session_questions`.
  with merged as (
    select q.id, q.rang as position, q.tries, q.correct, q.skipped, q.settled,
           e.type, e.subject_code, e.text_id, e.content, t.slug as text_slug
      from public.session_questions(p_session_id) as q
      join public.exercises as e on e.id = q.id
      left join public.texts as t on t.id = e.text_id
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
         ) order by m.position)
           filter (where v_open or m.tries > 0 or m.skipped), '[]'::jsonb),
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
$function$;

-- ========================================================= l'exercice du jour
CREATE OR REPLACE FUNCTION public.daily_exercise(p_child_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_parent_id uuid;
  v_level text;
  v_timezone text;
  v_today date;
  v_seconds integer := public.app_setting_int('daily_exercise_seconds_per_item', 90);
  v_subject text;
  v_count integer;
  v_done boolean;
begin
  select c.parent_id, c.level_code, coalesce(p.timezone, 'Europe/Paris')
    into v_parent_id, v_level, v_timezone
    from public.children as c
    join public.parents as p on p.id = c.parent_id
   where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  -- Le jour de la FAMILLE, pas celui du serveur. Même calcul que child_streak.
  v_today := (public.app_now(v_parent_id) at time zone v_timezone)::date;

  -- Une série d'entraînement du jour, avec au moins une réponse, et FINIE : fermée, ou dont
  -- toutes les questions sont réglées. L'enfant qui a tout fait et part sans toucher
  -- « Terminer » a fait son exercice du jour.
  select exists (
           select 1
             from public.attempt_sessions as s
            where s.child_id = p_child_id
              and s.kind = 'practice'
              and (s.started_at at time zone v_timezone)::date = v_today
              and exists (
                    select 1
                      from public.attempts as a
                     where a.session_id = s.id
                       and a.outcome = 'answered'
                  )
              and (s.ended_at is not null
                   or not exists (select 1 from public.session_questions(s.id) as q
                                   where not q.settled))
         )
    into v_done;

  with jouables as (
    select s.code,
           s.sort_order,
           count(e.id) as items
      from public.subjects as s
      join public.exercises as e
        on e.subject_code = s.code
       and e.level_code = v_level
       and e.status = 'published'
       and (e.publish_at is null or e.publish_at <= now())
       and e.type in ('reformulation', 'comprehension')
     where s.is_active
     group by s.code, s.sort_order
    having count(e.id) > 0
  ),
  derniere_fois as (
    select a.subject_code,
           max(a.started_at) as vue_le
      from public.attempt_sessions as a
     where a.child_id = p_child_id
       and a.subject_code is not null
     group by a.subject_code
  )
  select j.code, j.items::integer
    into v_subject, v_count
    from jouables as j
    left join derniere_fois as d on d.subject_code = j.code
   -- `nulls first` : une matière jamais ouverte passe devant toutes les autres.
   order by d.vue_le asc nulls first, j.sort_order asc
   limit 1;

  if v_subject is null then
    -- Honnête plutôt que vide : l'écran doit pouvoir dire « rien aujourd'hui »
    -- au lieu d'afficher une carte qui mène à une page sans question.
    return jsonb_build_object('available', false, 'day', v_today, 'done_today', v_done);
  end if;

  return jsonb_build_object(
    'available', true,
    'day', v_today,
    'done_today', v_done,
    'subject_code', v_subject,
    'item_count', v_count,
    -- Arrondi à la minute SUPÉRIEURE : annoncer 7 min pour 7 min 30 est une
    -- petite promesse non tenue, et un enfant les remarque.
    'minutes', greatest(1, ceil((v_count * v_seconds)::numeric / 60)::integer)
  );
end;
$function$;

comment on function public.daily_exercise is
  'Exercice du jour : matière la moins récemment ouverte, et `done_today` quand une série d''entraînement du jour est finie, ou que toutes ses questions sont réglées.';

-- ======================================================= les séries abandonnées
CREATE OR REPLACE FUNCTION public.close_abandoned_sessions()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_minutes integer := public.app_setting_int('attempts_abandon_after_minutes', 10);
  v_closed integer;
begin
  with stale as (
    select s.id, c.parent_id
      from public.attempt_sessions as s
      join public.children as c on c.id = s.child_id
     where s.ended_at is null
       -- La dernière trace de travail : une réponse, ou une page tournée dans un texte que
       -- CETTE série interroge. Lire autre chose, c'est avoir quitté la série.
       and greatest(
             s.started_at,
             (select max(a.answered_at) from public.attempts as a where a.session_id = s.id),
             (select max(r.updated_at)
                from public.reading_progress as r
               where r.child_id = s.child_id
                 and r.resource_type = 'text'
                 and s.kind = 'practice'
                 and (r.resource_id = s.text_id
                      or (s.text_id is null
                          and exists (
                                select 1
                                  from public.exercises as e
                                 where e.text_id = r.resource_id
                                   and e.type = 'comprehension'
                                   and e.level_code = s.level_code
                                   and (s.subject_code is null or e.subject_code = s.subject_code)
                              ))))
           ) < now() - make_interval(mins => v_minutes)
  )
  update public.attempt_sessions as s
     set ended_at = public.app_now(stale.parent_id),
         result = s.result || jsonb_build_object('abandoned', true)
    from stale
   where s.id = stale.id;

  get diagnostics v_closed = row_count;
  return v_closed;
end;
$function$;

comment on function public.close_abandoned_sessions is
  'Ferme les séries sans activité depuis le délai réglé. Une réponse est une activité, une page tournée dans un texte de la série aussi.';

-- ================================================================= la réponse
-- Le temps passe en `bigint` : une horloge remise à l'heure donne un écart qui ne tient pas
-- dans un `integer`, et la réponse était refusée avant même d'entrer ici. Changer un type
-- demande de recréer la fonction ; les noms des paramètres ne changent pas, donc les
-- applications installées continuent d'appeler la même.
drop function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome, boolean);

create function public.record_attempt(p_session_id uuid, p_exercise_id uuid, p_choice_id text DEFAULT NULL::text, p_item_index integer DEFAULT 0, p_hints_used integer DEFAULT 0, p_client_elapsed_ms bigint DEFAULT NULL::bigint, p_outcome attempt_outcome DEFAULT 'answered'::attempt_outcome, p_skip_if_unpublished boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_child_id uuid;
  v_parent_id uuid;
  v_ended_at timestamptz;
  v_max_tries integer;
  v_answered integer;
  v_highest integer;
  v_attempt_no integer;
  v_correct_choice text;
  v_exercise_published boolean;
  v_is_correct boolean;
  v_now timestamptz;
  v_started_at timestamptz;
  v_choice_id text := nullif(btrim(coalesce(p_choice_id, '')), '');
  -- Ce qui sera réellement écrit. Il ne vaut pas toujours `p_outcome` : une
  -- réponse sur un exercice dépublié devient un saut quand l'appelant l'a
  -- demandé.
  v_outcome public.attempt_outcome := p_outcome;
  -- `true` seulement quand la fonction a changé le geste d'elle-même. Le
  -- retour le dit, pour qu'un client sache distinguer « l'enfant a passé la
  -- question » de « la question a disparu sous ses yeux » et choisisse son
  -- message.
  v_auto_skipped boolean := false;
  v_solved public.attempts%rowtype;
begin
  select s.child_id, c.parent_id, s.ended_at
    into v_child_id, v_parent_id, v_ended_at
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  -- Une série commencée quand l'accès était ouvert se finit : la réponse d'un enfant ne se
  -- perd pas à la seconde où l'accès se ferme.
  if not public.has_active_access(v_parent_id)
     and not public.session_can_finish(p_session_id) then
    raise exception 'Abonnement nécessaire pour continuer les exercices.'
      using errcode = 'OL020';
  end if;

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

  select e.correct_choice_id,
         (e.status = 'published' and (e.publish_at is null or e.publish_at <= now()))
    into v_correct_choice, v_exercise_published
    from public.exercises as e
   where e.id = p_exercise_id;

  -- L'exercice n'a JAMAIS existé : aucun geste n'a de sens dessus, et le
  -- drapeau n'ouvre pas la porte à un identifiant inventé.
  if v_correct_choice is null then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  -- UN EXERCICE PORTE UNE QUESTION, donc un seul numéro : zéro, celui que les trois
  -- clients envoient. Tout autre désigne une question qui n'existe pas.
  if p_item_index is distinct from 0 then
    raise exception 'Cet exercice ne porte pas de question %.', p_item_index
      using errcode = 'OL012';
  end if;

  if length(v_choice_id) > 100 then
    raise exception 'Réponse trop longue.' using errcode = 'OL073';
  end if;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  -- DÉJÀ RÉUSSIE DANS CETTE SÉRIE. Un envoi répété, ou un écran en retard : la réussite est
  -- acquise, on rend le résultat d'origine et on n'écrit rien.
  select a.* into v_solved
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index
     and a.is_correct
   order by a.attempt_no
   limit 1;

  if found then
    return jsonb_build_object(
      'is_correct', true,
      'attempt_no', v_solved.attempt_no,
      'tries_left', greatest(v_max_tries - v_solved.attempt_no, 0),
      'hints_used', v_solved.hints_used,
      'outcome', v_solved.outcome,
      'auto_skipped', false
    );
  end if;

  -- IL EXISTE MAIS N'EST PLUS PUBLIÉ. On refuse toujours de le NOTER — on ne
  -- note personne sur une question retirée. Mais si l'appelant a dit qu'il
  -- était au milieu d'une série, on SAUTE ici, dans la même transaction, au
  -- lieu de lui renvoyer OL012 pour qu'il rappelle la fonction.
  if p_outcome = 'answered' and not v_exercise_published then
    if p_skip_if_unpublished then
      v_outcome := 'skipped';
      v_auto_skipped := true;
      -- Un saut ne porte aucune réponse : le choix coché ne veut plus rien
      -- dire sur une question qui ne sera pas notée.
      v_choice_id := null;
    else
      raise exception 'Exercice introuvable ou non publié.'
        using errcode = 'OL012';
    end if;
  end if;

  v_now := public.app_now(v_parent_id);

  select count(*) filter (where a.outcome = 'answered')::integer,
         coalesce(max(a.attempt_no), 0)::integer
    into v_answered, v_highest
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  -- Le plafond ne compte QUE les réponses, et il ne s'applique donc pas à un
  -- saut : sauter une question déjà essayée deux fois doit rester possible,
  -- sinon on retombe dans l'impasse qu'on corrige.
  if v_outcome = 'answered' and v_answered + 1 > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  -- Deux plages de numéros qui ne se touchent pas (audit de la PR 26, point 4) :
  -- une réponse prend son rang parmi les réponses, un saut prend un numéro
  -- au-dessus du plafond et au-dessus de tout ce qui existe.
  v_attempt_no := case
                    when v_outcome = 'answered' then v_answered + 1
                    else greatest(v_highest, v_max_tries) + 1
                  end;

  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (v_outcome = 'answered' and v_choice_id is not null and v_choice_id = v_correct_choice);

  insert into public.attempts (
    session_id, child_id, exercise_id, item_index, attempt_no,
    answer, is_correct, hints_used, started_at, answered_at,
    client_elapsed_ms, outcome
  ) values (
    p_session_id, v_child_id, p_exercise_id, p_item_index, v_attempt_no,
    case when v_choice_id is null then null else jsonb_build_object('choice_id', v_choice_id) end,
    v_is_correct,
    greatest(coalesce(p_hints_used, 0), 0),
    v_started_at,
    case when v_outcome = 'answered' then v_now else null end,
    -- Le temps vient de l'horloge de l'appareil. Impossible (négatif, plus de 24 heures), il
    -- est INCONNU : la réponse compte, et le total du parent n'est pas gonflé d'un jour.
    case when p_client_elapsed_ms between 0 and 86400000 then p_client_elapsed_ms::integer end,
    v_outcome
  );

  return jsonb_build_object(
    'is_correct', v_is_correct,
    'attempt_no', v_attempt_no,
    -- Ce qui reste se compte en RÉPONSES, pas en lignes.
    'tries_left', case
                    when v_outcome = 'answered' then greatest(v_max_tries - (v_answered + 1), 0)
                    else 0
                  end,
    'hints_used', greatest(coalesce(p_hints_used, 0), 0),
    -- C'est CETTE clé que l'écran lit, et non l'absence d'erreur : elle dit
    -- `skipped` quand la question a été écartée, quelle qu'en soit la raison.
    'outcome', v_outcome,
    -- Et celle-ci dit POURQUOI, quand la base a tranché seule.
    'auto_skipped', v_auto_skipped
  );
end;
$function$;

comment on function public.record_attempt is
  'Enregistre une réponse et la corrige. Une question déjà réussie dans la série rend son résultat d''origine, sans nouvelle ligne. Un temps impossible est noté inconnu.';

revoke execute on function public.record_attempt(uuid, uuid, text, integer, integer, bigint, public.attempt_outcome, boolean) from public, anon, authenticated;
grant execute on function public.record_attempt(uuid, uuid, text, integer, integer, bigint, public.attempt_outcome, boolean) to authenticated;
