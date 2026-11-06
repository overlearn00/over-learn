-- L'ABONNEMENT, ET LE DROIT D'ACCÈS QUI EN DÉCOULE.
--
-- Deux règles valent d'être posées avant le code.
--
-- 1. AUCUNE ÉCRITURE CLIENTE, jamais, même authentifiée. Un parent qui pourrait
--    écrire ici s'offrirait l'abonnement. Seul le webhook Stripe écrit, avec la
--    clé secrète, côté serveur.
--
-- 2. LE DROIT D'ACCÈS SE CALCULE EN POSTGRES, pas dans Next.js. Le web, iOS et
--    Android partagent ce backend : une règle écrite côté web ne serait
--    appliquée que sur un client sur trois, et ce serait justement celui qu'on
--    peut modifier.
--
-- Le prix n'est PAS stocké ici. Il vit chez Stripe, et nous ne gardons que le
-- `lookup_key` : changer de tarif devient un geste dans le tableau de bord
-- Stripe, pas une migration. Stocker un montant en base garantirait qu'il
-- diverge un jour de ce qui est réellement facturé.

create type public.subscription_status as enum (
  'trialing', 'active', 'past_due', 'canceled', 'incomplete'
);

create table public.subscriptions (
  parent_id uuid primary key references public.parents (id) on delete cascade,
  stripe_customer_id text unique,
  stripe_subscription_id text unique,
  -- Référence du tarif chez Stripe, par clé stable et non par identifiant.
  price_lookup_key text,
  status public.subscription_status not null default 'incomplete',
  child_count integer not null default 1,
  current_period_end timestamptz,
  cancel_at timestamptz,
  trial_end timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint subscriptions_child_count_positive check (child_count between 1 and 12)
);

comment on table public.subscriptions is
  'Abonnement Stripe d''un compte parent. Écrite par le webhook uniquement, jamais par un client.';
comment on column public.subscriptions.price_lookup_key is
  'Clé de tarif Stripe. Le montant n''est pas stocké : il diverge toujours un jour de ce qui est facturé.';

create trigger subscriptions_set_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

alter table public.subscriptions enable row level security;

-- Lecture seule pour le parent concerné. Aucune écriture, pour personne.
revoke all on public.subscriptions from public, anon, authenticated;
grant select on public.subscriptions to authenticated;

create policy subscriptions_read_own on public.subscriptions
  for select to authenticated
  using (parent_id = auth.uid());

-- ------------------------------------------------- idempotence du webhook
-- Stripe rejoue ses événements. Sans trace, un « abonnement annulé » rejoué
-- après un « abonnement repris » fermerait l'accès d'un compte en règle.
create table public.stripe_events (
  id text primary key,
  type text not null,
  received_at timestamptz not null default now()
);

comment on table public.stripe_events is
  'Événements Stripe déjà traités. Stripe rejoue : sans cette table, un rejeu écraserait un état plus récent.';

alter table public.stripe_events enable row level security;
revoke all on public.stripe_events from public, anon, authenticated;

-- ------------------------------------------------------- droit d'accès
-- La question que pose chaque écran payant : cet enfant peut-il travailler ?
--
-- Trois façons d'avoir accès :
--   1. un abonnement actif (ou en période d'essai chez Stripe) ;
--   2. un abonnement résilié mais dont la période payée court encore — on ne
--      coupe pas un service déjà payé ;
--   3. l'essai gratuit du compte, compté depuis sa création.
create or replace function public.has_active_access(p_parent_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_now timestamptz := public.app_now(p_parent_id);
  v_status public.subscription_status;
  v_period_end timestamptz;
  v_created timestamptz;
  v_trial_days integer := public.app_setting_int('subscription_trial_days', 7);
begin
  select status, current_period_end
    into v_status, v_period_end
    from public.subscriptions
   where parent_id = p_parent_id;

  if v_status in ('active', 'trialing') then
    return true;
  end if;

  -- Résilié ou impayé, mais la période en cours n'est pas finie : l'accès
  -- reste ouvert jusqu'à son terme. Couper un service déjà payé serait du vol.
  if v_period_end is not null and v_period_end > v_now then
    return true;
  end if;

  if v_trial_days > 0 then
    select created_at into v_created from public.parents where id = p_parent_id;
    if v_created is not null and v_created + make_interval(days => v_trial_days) > v_now then
      return true;
    end if;
  end if;

  return false;
end;
$fn$;

comment on function public.has_active_access is
  'Droit d''accès d''un compte : abonnement, période payée restante, ou essai gratuit. Calculé en base, pour les trois clients.';

-- Ce que voit l'écran : le droit, et de quoi l'expliquer sans deviner.
create or replace function public.access_state(p_parent_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid := coalesce(p_parent_id, auth.uid());
  v_now timestamptz;
  v_created timestamptz;
  v_trial_days integer := public.app_setting_int('subscription_trial_days', 7);
  v_row public.subscriptions;
begin
  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Compte inconnu ou hors de cette session.' using errcode = 'OL010';
  end if;

  v_now := public.app_now(v_parent_id);
  select created_at into v_created from public.parents where id = v_parent_id;
  select * into v_row from public.subscriptions where parent_id = v_parent_id;

  return jsonb_build_object(
    'has_access', public.has_active_access(v_parent_id),
    'status', coalesce(v_row.status::text, 'none'),
    'child_count', coalesce(v_row.child_count, 0),
    'current_period_end', v_row.current_period_end,
    'cancel_at', v_row.cancel_at,
    'price_lookup_key', v_row.price_lookup_key,
    -- Fin de l'essai, pour l'afficher sans la recalculer côté client.
    'trial_ends_at',
      case
        when v_row.parent_id is not null then null
        when v_trial_days > 0 and v_created is not null
          then v_created + make_interval(days => v_trial_days)
        else null
      end,
    'expiry_behavior', public.app_setting_text('subscription_expiry_behavior', 'read_only'),
    'tier_child_count', public.app_setting_int('subscription_tier_child_count', 2)
  );
end;
$fn$;

comment on function public.access_state is
  'Droit d''accès et de quoi l''expliquer à l''écran : statut, fin de période, fin d''essai, comportement à l''expiration.';

revoke execute on function public.has_active_access(uuid) from public, anon, authenticated;
revoke execute on function public.access_state(uuid) from public, anon, authenticated;
grant execute on function public.has_active_access(uuid) to authenticated;
grant execute on function public.access_state(uuid) to authenticated;

-- ------------------------------------- l'accès ferme réellement les exercices
-- La règle ne vit pas seulement dans l'écran : `record_attempt` la vérifie.
-- Sans cela, l'API REST resterait ouverte à un compte expiré.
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

  -- Droit d'accès : vérifié ICI, et pas seulement sur l'écran du paywall.
  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour continuer les exercices.'
      using errcode = 'OL020';
  end if;

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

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

-- Même règle à l'ouverture d'une série : refuser à la première réponse ferait
-- commencer un exercice pour rien.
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

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour commencer une série.'
      using errcode = 'OL020';
  end if;

  insert into public.attempt_sessions (child_id, kind, subject_code, level_code, text_id, started_at)
  values (p_child_id, p_kind, p_subject_code, p_level_code, p_text_id, public.app_now(v_parent_id))
  returning id into v_session_id;

  return v_session_id;
end;
$fn$;

-- ---------------------------------------------------- réglages associés
create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_number numeric;
  v_text   text;
begin
  if new.key in (
    'max_children_per_account',
    'attempts_max_tries_per_item',
    'attempts_abandon_after_minutes',
    'attempts_raw_retention_months',
    'placement_items_per_subject',
    'placement_mastery_threshold_pct',
    'notifications_quiet_hours_start',
    'notifications_quiet_hours_end',
    'notifications_max_per_week',
    'subscription_trial_days',
    'subscription_tier_child_count'
  ) then
    if jsonb_typeof(new.value) <> 'number' then
      raise exception '% doit être un nombre.', new.key using errcode = 'check_violation';
    end if;

    v_number := (new.value #>> '{}')::numeric;

    if v_number <> floor(v_number) then
      raise exception '% doit être un entier.', new.key using errcode = 'check_violation';
    end if;

    if new.key = 'max_children_per_account' and v_number not between 1 and 12 then
      raise exception 'max_children_per_account doit être un entier entre 1 et 12.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'attempts_max_tries_per_item' and v_number not between 1 and 5 then
      raise exception 'attempts_max_tries_per_item doit être un entier entre 1 et 5.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'attempts_abandon_after_minutes' and v_number not between 1 and 120 then
      raise exception 'attempts_abandon_after_minutes doit être un entier entre 1 et 120.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'attempts_raw_retention_months' and v_number not between 1 and 60 then
      raise exception 'attempts_raw_retention_months doit être un entier entre 1 et 60.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'placement_items_per_subject' and v_number not between 4 and 40 then
      raise exception 'placement_items_per_subject doit être un entier entre 4 et 40.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'placement_mastery_threshold_pct' and v_number not between 50 and 95 then
      raise exception 'placement_mastery_threshold_pct doit être un entier entre 50 et 95.'
        using errcode = 'check_violation';
    end if;

    if new.key in ('notifications_quiet_hours_start', 'notifications_quiet_hours_end')
       and v_number not between 0 and 23 then
      raise exception '% doit être une heure entre 0 et 23.', new.key
        using errcode = 'check_violation';
    end if;

    if new.key = 'notifications_max_per_week' and v_number not between 0 and 14 then
      raise exception 'notifications_max_per_week doit être un entier entre 0 et 14.'
        using errcode = 'check_violation';
    end if;

    -- Zéro est permis : il coupe l'essai gratuit sans rien désinstaller.
    -- Soixante jours est une borne haute : au-delà, ce n'est plus un essai.
    if new.key = 'subscription_trial_days' and v_number not between 0 and 60 then
      raise exception 'subscription_trial_days doit être un entier entre 0 et 60.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'subscription_tier_child_count' and v_number not between 1 and 12 then
      raise exception 'subscription_tier_child_count doit être un entier entre 1 et 12.'
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  if new.key in ('attempts_hint_counts_as_correct', 'attempts_show_timer_to_child') then
    if jsonb_typeof(new.value) <> 'boolean' then
      raise exception '% doit valoir true ou false.', new.key using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if new.key = 'attempts_parent_visibility' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or v_text not in ('aggregate', 'detail') then
      raise exception 'attempts_parent_visibility doit valoir "aggregate" ou "detail".'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if new.key = 'avatar_unlock_mode' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or v_text not in ('badge', 'free') then
      raise exception 'avatar_unlock_mode doit valoir "badge" ou "free".'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if new.key = 'subscription_expiry_behavior' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or v_text not in ('read_only', 'blocked') then
      raise exception 'subscription_expiry_behavior doit valoir "read_only" ou "blocked".'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if new.key = 'subscription_price_lookup_key' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or length(btrim(v_text)) = 0 then
      raise exception 'subscription_price_lookup_key doit être une clé de tarif Stripe non vide.'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  raise exception 'Clé de réglage inconnue : %. L''ajouter demande une migration, pour que la règle soit écrite.', new.key
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

insert into public.app_settings (key, value, description) values
  ('subscription_trial_days', '7',
   'Jours d''essai gratuit depuis la création du compte. Zéro coupe l''essai.'),
  ('subscription_tier_child_count', '2',
   'Nombre d''enfants couverts par le palier affiché.'),
  -- `read_only` : à l'expiration, la progression et les badges restent
  -- consultables, les exercices se ferment. Effacer l'écran de ce qu'un enfant
  -- a construit parce qu'un prélèvement a échoué serait une punition.
  ('subscription_expiry_behavior', '"read_only"',
   'À l''expiration : "read_only" (progression visible, exercices fermés) ou "blocked".'),
  ('subscription_price_lookup_key', '"overlearn_famille_mensuel"',
   'Clé du tarif Stripe. Changer de prix est un geste dans Stripe, pas une migration.')
on conflict (key) do nothing;
