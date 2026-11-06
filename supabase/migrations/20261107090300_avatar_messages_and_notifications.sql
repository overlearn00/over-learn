-- CE QUE L'APPLICATION DIT À LA FAMILLE.
--
-- Deux canaux, et une décision lourde au milieu.
--
-- === Les messages de l'avatar ===
--
-- Le document de départ prévoyait des « mots-clés d'urgence » : l'enfant écrit
-- à son avatar, et certains mots alertent la famille. Cette table ne le fait
-- pas, et ce n'est pas un oubli.
--
-- Détecter la détresse d'un mineur suppose de répondre à des questions
-- auxquelles personne ici ne peut répondre aujourd'hui : qui est prévenu — et
-- si le parent EST le problème ? sous quel délai ? qui lit à vingt-trois
-- heures un samedi ? que conserve-t-on, et combien de temps ? que dit-on à
-- l'enfant au moment où il écrit, puisque ce ne sera pas confidentiel ?
--
-- Sans astreinte humaine derrière, une détection est une promesse qu'on ne
-- tient pas : pire qu'une absence de détection, parce qu'un enfant qui a parlé
-- et que personne n'a lu a appris que parler ne sert à rien.
--
-- Donc : l'enfant ne tape AUCUN texte libre. Il choisit parmi des réponses
-- proposées. Rien à détecter, rien à conserver, aucune promesse. En face, une
-- carte d'aide atteignable à tout moment donne les numéros publics (119, 3114,
-- 15), sans déclencheur et sans journaliser qui l'ouvre.
--
-- === Les notifications ===
--
-- Dans l'application d'abord, par courriel ensuite. Heures calmes et plafond
-- hebdomadaire sont tenus par la base, sur l'heure applicative : un compte de
-- test peut donc simuler une semaine en une minute.

-- --------------------------------------------- messages de l'avatar
create table public.avatar_messages (
  id uuid primary key default extensions.gen_random_uuid(),
  child_id uuid not null references public.children (id) on delete cascade,
  -- Clé `ui_strings` : la formulation reste modifiable par l'administration
  -- sans migration, et traduite comme le reste de l'interface.
  message_key text not null,
  params jsonb not null default '{}'::jsonb,
  shown_at timestamptz not null,
  -- Réponse de l'enfant, prise dans une liste FERMÉE. Jamais du texte libre.
  reply_choice text,
  replied_at timestamptz,
  constraint avatar_messages_params_is_object check (jsonb_typeof(params) = 'object'),
  constraint avatar_messages_reply_known
    check (reply_choice is null or reply_choice in ('merci', 'encore', 'plus-tard')),
  constraint avatar_messages_reply_dated
    check ((reply_choice is null) = (replied_at is null))
);

comment on table public.avatar_messages is
  'Messages ÉMIS PAR L''APPLICATION vers l''enfant. L''enfant répond par un choix fermé, jamais par du texte libre.';
comment on column public.avatar_messages.reply_choice is
  'Choix pris dans une liste fermée. Aucun texte écrit par un enfant n''est stocké, nulle part.';

create index avatar_messages_child_idx on public.avatar_messages (child_id, shown_at desc);

alter table public.avatar_messages enable row level security;

revoke all on public.avatar_messages from public, anon, authenticated;
grant select on public.avatar_messages to authenticated;

create policy avatar_messages_read_own on public.avatar_messages
  for select to authenticated
  using (
    exists (
      select 1 from public.children as c
       where c.id = avatar_messages.child_id
         and c.parent_id = auth.uid()
    )
  );

-- Émission : serveur uniquement. Un client qui pourrait écrire ici ferait dire
-- n'importe quoi à l'avatar, sur l'écran d'un enfant.
create or replace function public.push_avatar_message(
  p_child_id uuid,
  p_message_key text,
  p_params jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_id uuid;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;
  if v_parent_id is null then
    return null;
  end if;

  insert into public.avatar_messages (child_id, message_key, params, shown_at)
  values (p_child_id, p_message_key, coalesce(p_params, '{}'::jsonb), public.app_now(v_parent_id))
  returning id into v_id;

  return v_id;
end;
$fn$;

comment on function public.push_avatar_message is
  'Fait dire quelque chose à l''avatar. Serveur uniquement : aucun client ne peut écrire sur cet écran.';

-- Réponse de l'enfant : un choix, vérifié contre la liste fermée.
create or replace function public.record_avatar_reply(p_message_id uuid, p_choice text)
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
    from public.avatar_messages as m
    join public.children as c on c.id = m.child_id
   where m.id = p_message_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Message inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  if p_choice not in ('merci', 'encore', 'plus-tard') then
    raise exception 'Réponse inconnue.' using errcode = 'OL018';
  end if;

  update public.avatar_messages
     set reply_choice = p_choice,
         replied_at = public.app_now(v_parent_id)
   where id = p_message_id;
end;
$fn$;

revoke execute on function public.push_avatar_message(uuid, text, jsonb) from public, anon, authenticated;
revoke execute on function public.record_avatar_reply(uuid, text) from public, anon, authenticated;
grant execute on function public.record_avatar_reply(uuid, text) to authenticated;

-- Un badge gagné fait parler l'avatar. C'est le seul message automatique de
-- cette phase : mieux vaut un message rare et vrai qu'un flot d'encouragements.
create or replace function public.avatar_congratulates_badge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform public.push_avatar_message(
    new.child_id, 'avatar.badge.earned', jsonb_build_object('badge', new.badge_code));
  return null;
end;
$fn$;

create trigger student_badges_avatar_message
  after insert on public.student_badges
  for each row execute function public.avatar_congratulates_badge();

revoke execute on function public.avatar_congratulates_badge() from public, anon, authenticated;

-- ------------------------------------------------------- notifications
alter table public.parents
  add column notification_prefs jsonb not null default '{"in_app": true, "email": false}'::jsonb,
  -- Les heures calmes n'ont de sens que dans l'heure de la FAMILLE. Évaluées
  -- en UTC, « 21 h » tombe à 22 h une partie de l'année, et ailleurs qu'en
  -- France, n'importe quand. Défaut : Europe/Paris, puisque le produit
  -- s'adresse à des élèves français ; la colonne existe pour le jour où ce ne
  -- sera plus vrai.
  add column timezone text not null default 'Europe/Paris',
  add constraint parents_notification_prefs_is_object
    check (jsonb_typeof(notification_prefs) = 'object');

-- Une contrainte CHECK ne peut pas lire une table : le contrôle du fuseau
-- passe donc par une fonction immuable au sens de Postgres. Un fuseau inconnu
-- ferait basculer tout le calcul des heures calmes sans que rien ne proteste.
create or replace function public.is_known_timezone(p_name text)
returns boolean
language sql
stable
set search_path = ''
as $fn$
  select exists (select 1 from pg_catalog.pg_timezone_names where name = p_name)
$fn$;

alter table public.parents
  add constraint parents_timezone_known
    check (public.is_known_timezone(timezone));

revoke execute on function public.is_known_timezone(text) from public, anon;

comment on column public.parents.notification_prefs is
  'Canaux choisis par le parent. Aucun traceur, aucune notification poussée : application et courriel seulement.';

create table public.notifications (
  id uuid primary key default extensions.gen_random_uuid(),
  parent_id uuid not null references public.parents (id) on delete cascade,
  kind text not null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null,
  read_at timestamptz,
  sent_at timestamptz,
  constraint notifications_payload_is_object check (jsonb_typeof(payload) = 'object'),
  constraint notifications_kind_known
    check (kind in ('badge', 'weekly-summary', 'inactivity'))
);

comment on table public.notifications is
  'Boîte d''envoi des messages au parent. Heures calmes et plafond tenus par la base.';

create index notifications_parent_idx on public.notifications (parent_id, created_at desc);

alter table public.notifications enable row level security;

revoke all on public.notifications from public, anon, authenticated;
grant select on public.notifications to authenticated;

create policy notifications_read_own on public.notifications
  for select to authenticated
  using (parent_id = auth.uid());

-- Marquer comme lu : la seule écriture qu'un parent fait sur sa boîte, et elle
-- passe par une fonction pour qu'aucune autre colonne ne bouge.
create or replace function public.mark_notifications_read()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  if auth.uid() is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  update public.notifications
     set read_at = public.app_now(auth.uid())
   where parent_id = auth.uid() and read_at is null;

  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

-- Émission, avec les deux garde-fous. Serveur uniquement.
create or replace function public.notify_parent(
  p_parent_id uuid,
  p_kind text,
  p_payload jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_now timestamptz := public.app_now(p_parent_id);
  v_hour integer;
  v_start integer := public.app_setting_int('notifications_quiet_hours_start', 21);
  v_end integer := public.app_setting_int('notifications_quiet_hours_end', 8);
  v_max integer := public.app_setting_int('notifications_max_per_week', 3);
  v_recent integer;
  v_id uuid;
  v_in_app boolean;
  v_timezone text;
begin
  select coalesce((notification_prefs ->> 'in_app')::boolean, true)
    into v_in_app
    from public.parents
   where id = p_parent_id;

  if not coalesce(v_in_app, true) then
    return null;
  end if;

  select timezone into v_timezone from public.parents where id = p_parent_id;
  v_hour := extract(hour from (v_now at time zone coalesce(v_timezone, 'Europe/Paris')))::integer;

  -- Heures calmes : la fenêtre peut passer minuit (21 h → 8 h), d'où les deux
  -- formes de comparaison. Une notification n'est pas perdue, elle n'est
  -- simplement pas créée : rien ne justifie de réveiller une famille.
  if (v_start < v_end and v_hour >= v_start and v_hour < v_end)
     or (v_start > v_end and (v_hour >= v_start or v_hour < v_end)) then
    return null;
  end if;

  select count(*)
    into v_recent
    from public.notifications
   where parent_id = p_parent_id
     and created_at > v_now - interval '7 days';

  if v_recent >= v_max then
    return null;
  end if;

  insert into public.notifications (parent_id, kind, payload, created_at)
  values (p_parent_id, p_kind, coalesce(p_payload, '{}'::jsonb), v_now)
  returning id into v_id;

  return v_id;
end;
$fn$;

comment on function public.notify_parent is
  'Crée une notification si les heures calmes et le plafond hebdomadaire le permettent. Jamais appelée par un client.';

revoke execute on function public.notify_parent(uuid, text, jsonb) from public, anon, authenticated;
revoke execute on function public.mark_notifications_read() from public, anon, authenticated;
grant execute on function public.mark_notifications_read() to authenticated;

-- Un badge prévient aussi le parent — dans son application, jamais en poussant
-- une alerte sur son téléphone.
create or replace function public.notify_parent_of_badge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
begin
  select parent_id into v_parent_id from public.children where id = new.child_id;
  if v_parent_id is not null then
    perform public.notify_parent(
      v_parent_id, 'badge',
      jsonb_build_object('child_id', new.child_id, 'badge', new.badge_code));
  end if;
  return null;
end;
$fn$;

create trigger student_badges_notify_parent
  after insert on public.student_badges
  for each row execute function public.notify_parent_of_badge();

revoke execute on function public.notify_parent_of_badge() from public, anon, authenticated;

-- ---------------------------------------------------- réglages associés
-- Ils arrivent AVEC leur écran, comme les précédents.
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
    'notifications_max_per_week'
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

    -- Heures : 0 à 23. Début et fin égaux voudraient dire « jamais de
    -- notification », ce qui se règle par le plafond à zéro, pas par une
    -- fenêtre vide.
    if new.key in ('notifications_quiet_hours_start', 'notifications_quiet_hours_end')
       and v_number not between 0 and 23 then
      raise exception '% doit être une heure entre 0 et 23.', new.key
        using errcode = 'check_violation';
    end if;

    -- Zéro est permis : il coupe les notifications sans rien désinstaller.
    if new.key = 'notifications_max_per_week' and v_number not between 0 and 14 then
      raise exception 'notifications_max_per_week doit être un entier entre 0 et 14.'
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

  raise exception 'Clé de réglage inconnue : %. L''ajouter demande une migration, pour que la règle soit écrite.', new.key
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

insert into public.app_settings (key, value, description) values
  ('avatar_unlock_mode', '"badge"',
   'Déblocage des pièces d''avatar : "badge" (gagnées) ou "free" (toutes ouvertes).'),
  ('notifications_quiet_hours_start', '21',
   'Heure à partir de laquelle plus aucune notification n''est créée.'),
  ('notifications_quiet_hours_end', '8',
   'Heure à partir de laquelle les notifications reprennent.'),
  ('notifications_max_per_week', '3',
   'Notifications au maximum sur sept jours glissants. Zéro les coupe sans rien désinstaller.')
on conflict (key) do nothing;
