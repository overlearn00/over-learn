-- Une question qui disparaît ne ferme plus la série.
--
-- DÉFAUT BLOQUANT relevé à la recette manuelle du 11 novembre 2026 (n° 1).
-- Au milieu d'une série, la validation d'une question répondait
-- « Cet exercice n'est pas disponible. » (OL012) et l'écran ne proposait plus
-- que « Terminer », qui abandonnait TOUTE la série. Aucun moyen de passer à la
-- suivante.
--
-- Le chemin est atteignable par une vraie famille : il suffit qu'Aïda dépublie
-- ou archive un exercice pendant qu'un enfant est en train de le faire. La
-- fenêtre est courte, mais l'enfant qui tombe dedans perd sa série.
--
-- CE QUI CHANGE ICI. La porte de publication ne s'applique plus qu'à une
-- tentative RÉPONDUE. Marquer une question « sautée » reste possible sur un
-- exercice qui vient d'être dépublié — c'est même la seule chose qui ait du
-- sens : la question existait il y a trente secondes, l'enfant l'a vue, et
-- l'application doit pouvoir dire « celle-là ne compte pas » au lieu de rester
-- coincée dessus.
--
-- CE QUI NE CHANGE PAS. Une tentative répondue exige toujours un exercice
-- publié : c'est elle qui compte dans les progrès, et on ne note pas un enfant
-- sur une question retirée. L'exercice doit exister — un identifiant inventé
-- lève toujours OL012.
--
-- Une question sautée ne compte dans AUCUN chiffre : `child_metrics` agrège
-- `outcome = 'answered'`, donc l'écran de fin ne la voit pas. C'est ce que le
-- brief demande — « l'écran de fin ne compte que les questions répondues ».

create or replace function public.record_attempt(
  p_session_id uuid,
  p_exercise_id uuid,
  -- `default null` : sauter une question n'est le choix d'AUCUNE proposition.
  -- Sans ce défaut, l'appelant devait inventer une valeur pour un champ qui
  -- n'a pas de sens ici, et la tentative sautée porterait une fausse réponse.
  p_choice_id text default null,
  p_item_index integer default 0,
  p_hints_used integer default 0,
  p_client_elapsed_ms integer default null,
  p_outcome public.attempt_outcome default 'answered'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_child_id uuid;
  v_parent_id uuid;
  v_ended_at timestamptz;
  v_max_tries integer;
  v_attempt_no integer;
  v_correct_choice text;
  v_exercise_exists boolean;
  v_is_correct boolean;
  v_now timestamptz;
  v_started_at timestamptz;
  -- La chaîne vide n'est pas un choix : elle vaut l'absence de choix.
  v_choice_id text := nullif(btrim(coalesce(p_choice_id, '')), '');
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

  -- Droit d'accès : vérifié ICI, et pas seulement sur l'écran du paywall.
  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour continuer les exercices.'
      using errcode = 'OL020';
  end if;

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

  select e.correct_choice_id,
         (e.status = 'published' and (e.publish_at is null or e.publish_at <= now()))
    into v_correct_choice, v_exercise_exists
    from public.exercises as e
   where e.id = p_exercise_id;

  -- L'exercice n'existe pas du tout : aucun geste n'a de sens dessus.
  if v_correct_choice is null then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  -- Il existe mais n'est plus publié : on refuse de le NOTER, on accepte de le
  -- SAUTER. C'est toute la correction.
  if p_outcome = 'answered' and not v_exercise_exists then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  v_now := public.app_now(v_parent_id);
  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  select count(*)::integer + 1
    into v_attempt_no
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  -- Le plafond d'essais ne s'applique qu'aux réponses : sauter une question
  -- déjà essayée deux fois doit rester possible, sinon on retombe dans
  -- l'impasse qu'on vient de corriger.
  if p_outcome = 'answered' and v_attempt_no > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (p_outcome = 'answered' and v_choice_id is not null and v_choice_id = v_correct_choice);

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
    case when p_outcome = 'answered' then v_now else null end,
    p_client_elapsed_ms,
    p_outcome
  );

  return jsonb_build_object(
    'is_correct', v_is_correct,
    'attempt_no', v_attempt_no,
    'tries_left', greatest(v_max_tries - v_attempt_no, 0),
    'hints_used', greatest(coalesce(p_hints_used, 0), 0),
    'outcome', p_outcome
  );
end;
$fn$;

comment on function public.record_attempt is
  'Enregistre une tentative. Une réponse exige un exercice publié ; une question SAUTÉE est acceptée même si l''exercice vient d''être dépublié, pour qu''une série ne se bloque jamais sur lui. Une question sautée ne compte dans aucun chiffre.';
