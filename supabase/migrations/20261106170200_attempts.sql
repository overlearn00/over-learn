-- LES TENTATIVES. La table la plus lourde de conséquences du projet.
--
-- Ce qu'on mesure : UNE LIGNE PAR RÉPONSE À UNE QUESTION, jamais par exercice.
-- Séries, badges, niveau de maîtrise et suivi parental se déduiront tous d'ici.
--
-- Ce qu'on NE stocke PAS : aucun score, aucune série, aucun niveau de maîtrise.
-- Tout cela se recalcule en SQL. Un score stocké se désynchronise le jour où la
-- règle change, et il faudrait alors réécrire l'histoire de chaque enfant.
--
-- Qui écrit : personne directement. Les clients n'ont aucun privilège d'écriture
-- sur ces tables. Tout passe par les fonctions ci-dessous, qui vérifient la
-- filiation, comptent les essais et posent les dates sur l'heure applicative.
-- Une règle écrite dans un formulaire ne protège que le navigateur ; l'API REST
-- de Supabase, elle, est publique.

create type public.attempt_session_kind as enum ('placement', 'practice', 'review');
create type public.attempt_outcome as enum ('answered', 'skipped', 'abandoned');

-- ------------------------------------------------------------- helpers
-- Le parent d'un enfant, pour poser l'heure applicative. SECURITY DEFINER
-- parce que la RLS de `children` s'appliquerait sinon à l'intérieur des
-- fonctions appelées par un trigger.
create or replace function public.child_parent_id(p_child_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $fn$
  select parent_id from public.children where id = p_child_id
$fn$;

comment on function public.child_parent_id is
  'Parent d''un profil enfant. Sert à poser l''heure applicative sur les tentatives.';

revoke execute on function public.child_parent_id(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------- sessions
create table public.attempt_sessions (
  id uuid primary key default extensions.gen_random_uuid(),
  child_id uuid not null references public.children (id) on delete cascade,
  kind public.attempt_session_kind not null,
  subject_code text references public.subjects (code) on update cascade,
  level_code text references public.school_levels (code) on update cascade,
  -- Série rattachée à un texte : les questions de compréhension se posent avec
  -- le texte sous les yeux. NULL = entraînement libre sur la matière.
  text_id uuid references public.texts (id) on delete set null,
  started_at timestamptz not null,
  ended_at timestamptz,
  -- Résultat d'un test de positionnement : niveau suggéré par matière. C'est
  -- une SUGGESTION ; children.level_code ne change jamais tout seul.
  result jsonb not null default '{}'::jsonb,
  constraint attempt_sessions_result_is_object check (jsonb_typeof(result) = 'object'),
  constraint attempt_sessions_ends_after_start check (ended_at is null or ended_at >= started_at)
);

comment on table public.attempt_sessions is
  'Une série de tentatives : test de positionnement, entraînement, révision.';

create index attempt_sessions_child_idx on public.attempt_sessions (child_id, started_at desc);

-- ------------------------------------------------------------ tentatives
create table public.attempts (
  id uuid primary key default extensions.gen_random_uuid(),
  session_id uuid not null references public.attempt_sessions (id) on delete cascade,
  child_id uuid not null references public.children (id) on delete cascade,
  exercise_id uuid not null references public.exercises (id) on delete cascade,
  item_index integer not null default 0,
  attempt_no integer not null,
  answer jsonb,
  is_correct boolean not null,
  hints_used integer not null default 0,
  started_at timestamptz not null,
  answered_at timestamptz,
  -- Temps RAPPORTÉ PAR LE CLIENT, donc non fiable : utilisable pour le confort
  -- de lecture du parent, jamais pour accorder un badge ni ouvrir un accès.
  -- Les horodatages serveur font foi.
  client_elapsed_ms integer,
  outcome public.attempt_outcome not null default 'answered',
  constraint attempts_item_index_positive check (item_index >= 0),
  constraint attempts_attempt_no_positive check (attempt_no >= 1),
  constraint attempts_hints_positive check (hints_used >= 0),
  constraint attempts_elapsed_sane check (client_elapsed_ms is null or client_elapsed_ms between 0 and 86400000),
  constraint attempts_answered_after_start check (answered_at is null or answered_at >= started_at),
  unique (session_id, exercise_id, item_index, attempt_no)
);

comment on table public.attempts is
  'Une ligne par réponse à une question. Aucun score stocké : tout se recalcule.';
comment on column public.attempts.client_elapsed_ms is
  'Durée annoncée par le navigateur. Non fiable : jamais utilisée pour un badge ni un droit d''accès.';
comment on column public.attempts.hints_used is
  'Nombre d''indices consultés. Une bonne réponse avec indice reste juste, mais les badges « sans aide » l''excluent.';

create index attempts_child_idx on public.attempts (child_id, answered_at desc);
create index attempts_session_idx on public.attempts (session_id);
create index attempts_exercise_idx on public.attempts (exercise_id);

-- ------------------------------------------------------------------ accès
alter table public.attempt_sessions enable row level security;
alter table public.attempts enable row level security;

-- Aucune écriture cliente. Ni insert, ni update, ni delete, même authentifié.
revoke all on public.attempt_sessions from public, anon, authenticated;
revoke all on public.attempts from public, anon, authenticated;
grant select on public.attempt_sessions to authenticated;
grant select on public.attempts to authenticated;

-- Un parent lit les sessions de SES enfants. La session porte le niveau
-- suggéré : il doit pouvoir le voir pour l'appliquer.
create policy attempt_sessions_read_own on public.attempt_sessions
  for select to authenticated
  using (
    exists (
      select 1 from public.children as c
       where c.id = attempt_sessions.child_id
         and c.parent_id = auth.uid()
    )
  );

-- Les tentatives DÉTAILLÉES ne sont lisibles que si le réglage l'autorise.
-- Par défaut il vaut « aggregate » : le parent voit la progression et les
-- notions à revoir, pas chaque réponse. Le détail transforme le suivi en
-- surveillance et coûte la confiance de l'enfant — et cette règle est tenue
-- par la base, pas par l'écran, sans quoi l'API REST la contournerait.
create policy attempts_read_own_when_detail on public.attempts
  for select to authenticated
  using (
    public.app_setting_text('attempts_parent_visibility', 'aggregate') = 'detail'
    and exists (
      select 1 from public.children as c
       where c.id = attempts.child_id
         and c.parent_id = auth.uid()
    )
  );

grant execute on function public.app_setting_text(text, text) to authenticated;

-- ------------------------------------------------- ouvrir une session
create or replace function public.start_attempt_session(
  p_child_id uuid,
  p_kind public.attempt_session_kind,
  p_subject_code text default null,
  p_level_code text default null,
  p_text_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_session_id uuid;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  insert into public.attempt_sessions (child_id, kind, subject_code, level_code, text_id, started_at)
  values (p_child_id, p_kind, p_subject_code, p_level_code, p_text_id, public.app_now(v_parent_id))
  returning id into v_session_id;

  return v_session_id;
end;
$fn$;

comment on function public.start_attempt_session is
  'Ouvre une série de tentatives pour un enfant du compte appelant. Date posée sur l''heure applicative.';

-- ------------------------------------------- enregistrer une réponse
-- Le cœur. Vérifie la filiation, compte les essais, tranche la justesse à
-- partir du contenu de l'exercice — jamais à partir de ce que dit le client.
create or replace function public.record_attempt(
  p_session_id uuid,
  p_exercise_id uuid,
  p_choice_id text,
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
  v_is_correct boolean;
  v_now timestamptz;
  v_started_at timestamptz;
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

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

  -- L'exercice doit être LISIBLE par un client : publié et à sa date. Sans ce
  -- contrôle, un identifiant deviné donnerait accès à un brouillon.
  select e.correct_choice_id
    into v_correct_choice
    from public.exercises as e
   where e.id = p_exercise_id
     and e.status = 'published'
     and (e.publish_at is null or e.publish_at <= now());

  if v_correct_choice is null then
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

  if v_attempt_no > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  -- Le premier essai part de l'ouverture de la session ; les suivants de la
  -- réponse précédente. Approximation assumée : le serveur ne sait pas quand
  -- l'enfant a vu la question, et le client n'est pas cru sur parole.
  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (p_outcome = 'answered' and p_choice_id is not null and p_choice_id = v_correct_choice);

  insert into public.attempts (
    session_id, child_id, exercise_id, item_index, attempt_no,
    answer, is_correct, hints_used, started_at, answered_at,
    client_elapsed_ms, outcome
  ) values (
    p_session_id, v_child_id, p_exercise_id, p_item_index, v_attempt_no,
    case when p_choice_id is null then null else jsonb_build_object('choice_id', p_choice_id) end,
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
    'hints_used', greatest(coalesce(p_hints_used, 0), 0)
  );
end;
$fn$;

comment on function public.record_attempt is
  'Enregistre une réponse. La justesse est tranchée par la base à partir de l''exercice publié, jamais par le client.';

-- ------------------------------------------------ clore une session
create or replace function public.end_attempt_session(
  p_session_id uuid,
  p_result jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
begin
  select c.parent_id
    into v_parent_id
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  if jsonb_typeof(coalesce(p_result, '{}'::jsonb)) <> 'object' then
    raise exception 'Le résultat d''une série doit être un objet.'
      using errcode = 'OL014';
  end if;

  update public.attempt_sessions
     set ended_at = public.app_now(v_parent_id),
         result = coalesce(p_result, '{}'::jsonb)
   where id = p_session_id
     and ended_at is null;
end;
$fn$;

comment on function public.end_attempt_session is
  'Clôt une série de tentatives et enregistre son résultat. Date posée sur l''heure applicative.';

-- --------------------------------------------------- abandon
-- L'abandon est constaté par la BASE, pas annoncé par le client : un navigateur
-- fermé n'envoie rien.
create or replace function public.close_abandoned_sessions()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_minutes integer := public.app_setting_int('attempts_abandon_after_minutes', 10);
  v_closed integer;
begin
  with stale as (
    select s.id, c.parent_id
      from public.attempt_sessions as s
      join public.children as c on c.id = s.child_id
     where s.ended_at is null
       and coalesce(
             (select max(a.answered_at) from public.attempts as a where a.session_id = s.id),
             s.started_at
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
$fn$;

comment on function public.close_abandoned_sessions is
  'Clôt les séries restées inactives au-delà du réglage. L''abandon se constate côté serveur : un navigateur fermé n''annonce rien.';

-- ------------------------------------------- conservation des réponses
-- Minimisation : on ne garde pas indéfiniment les réponses brutes d'un mineur.
-- Au-delà du réglage, le détail disparaît ; ce qui reste est le fait d'avoir
-- travaillé la notion, sa justesse et sa date. Assez pour une progression,
-- plus assez pour reconstituer ce qu'un enfant a répondu un soir de novembre.
create or replace function public.purge_attempt_details()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_months integer := public.app_setting_int('attempts_raw_retention_months', 12);
  v_purged integer;
begin
  update public.attempts
     set answer = null,
         client_elapsed_ms = null
   where answer is not null
     and coalesce(answered_at, started_at) < now() - make_interval(months => v_months);

  get diagnostics v_purged = row_count;
  return v_purged;
end;
$fn$;

comment on function public.purge_attempt_details is
  'Efface les réponses brutes au-delà du réglage de conservation. Garde la justesse et la date, qui suffisent à la progression.';

-- ------------------------------------------------- progression agrégée
-- Ce que voit le parent par défaut. Une fonction, et non une lecture directe :
-- le détail reste fermé par la RLS, l'agrégat passe par ici.
create or replace function public.child_progress(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_result jsonb;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  select jsonb_build_object(
    'answered', count(*) filter (where outcome = 'answered'),
    'correct', count(*) filter (where is_correct),
    'without_hints', count(*) filter (where is_correct and hints_used = 0),
    'abandoned', count(*) filter (where outcome = 'abandoned'),
    'minutes_spent', round(coalesce(sum(client_elapsed_ms), 0) / 60000.0, 1),
    'by_subject', coalesce(
      (select jsonb_object_agg(x.subject_code, x.stats)
         from (
           select e.subject_code,
                  jsonb_build_object(
                    'answered', count(*),
                    'correct', count(*) filter (where a.is_correct)
                  ) as stats
             from public.attempts as a
             join public.exercises as e on e.id = a.exercise_id
            where a.child_id = p_child_id
            group by e.subject_code
         ) as x),
      '{}'::jsonb)
  )
    into v_result
    from public.attempts
   where child_id = p_child_id;

  return coalesce(v_result, '{}'::jsonb);
end;
$fn$;

comment on function public.child_progress is
  'Progression agrégée d''un enfant du compte appelant. Jamais le détail des réponses.';

-- ------------------------------------------------------------ privilèges
revoke execute on function public.start_attempt_session(uuid, public.attempt_session_kind, text, text, uuid) from public, anon, authenticated;
revoke execute on function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome) from public, anon, authenticated;
revoke execute on function public.end_attempt_session(uuid, jsonb) from public, anon, authenticated;
revoke execute on function public.child_progress(uuid) from public, anon, authenticated;
revoke execute on function public.close_abandoned_sessions() from public, anon, authenticated;
revoke execute on function public.purge_attempt_details() from public, anon, authenticated;

grant execute on function public.start_attempt_session(uuid, public.attempt_session_kind, text, text, uuid) to authenticated;
grant execute on function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome) to authenticated;
grant execute on function public.end_attempt_session(uuid, jsonb) to authenticated;
grant execute on function public.child_progress(uuid) to authenticated;

-- L'entretien n'appartient à aucun client : ni l'abandon, ni la purge.

-- ------------------------------------------------- état d'une série
-- Le lecteur d'exercice doit savoir où il en est : quelles questions sont
-- réglées, combien d'essais restent sur la question en cours. Il ne peut pas
-- le lire dans `attempts`, dont le détail est fermé par défaut — et c'est très
-- bien ainsi.
--
-- Cette fonction rend donc l'ÉTAT DU JEU, pas les réponses : par exercice, le
-- nombre d'essais et la réussite. Rien de ce qui a été coché n'en sort.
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
           'correct', x.correct
         )), '[]'::jsonb)
    into v_items
    from (
      select a.exercise_id,
             a.item_index,
             count(*)::int as tries,
             bool_or(a.is_correct) as correct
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
  'État de jeu d''une série : essais et réussite par question. Jamais les réponses elles-mêmes.';

revoke execute on function public.attempt_session_state(uuid) from public, anon, authenticated;
grant execute on function public.attempt_session_state(uuid) to authenticated;
