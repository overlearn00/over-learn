-- ÉQUIPE, JOURNAL D'AUDIT ET ASSISTANCE (phase 3c).
--
-- Trois manques, et le premier est le plus gênant.
--
-- 1. AUCUNE TRACE DES GESTES SENSIBLES. Depuis la phase 3a, Aïda publie,
--    archive, règle et corrige des textes. Rien ne garde qui a fait quoi.
--    Tant qu'une seule personne travaille, cela ne se voit pas ; dès qu'elles
--    sont deux, « qui a dépublié cet exercice ? » devient une question sans
--    réponse. Et la seule façon d'y répondre après coup, c'est d'avoir
--    commencé à écrire avant.
--
-- 2. AUCUN MOYEN DE GÉRER L'ÉQUIPE SANS SQL. `staff_members` est une table
--    avec une politique RLS correcte, mais lister ses membres demande de
--    joindre `auth.users` — hors de portée d'un client — et nommer quelqu'un
--    demande son identifiant interne, que personne ne connaît par cœur.
--
-- 3. AUCUN ÉCRAN D'ASSISTANCE. Le rôle `support` existe depuis la phase 0 et
--    ne sert à rien : il peut lire `parents` et `children`, mais rien ne lui
--    dit où chercher. Un parent qui écrit « mon abonnement ne marche pas »
--    reste sans réponse.

-- ========================================================= le journal
create table public.admin_audit_log (
  id uuid primary key default extensions.gen_random_uuid(),
  -- L'auteur, et NULL quand le geste vient d'une migration ou d'une tâche
  -- d'entretien. Distinguer les deux compte : « personne » et « le système »
  -- ne sont pas la même réponse.
  actor_id uuid references auth.users (id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text not null,
  -- Ce que le geste a changé. JAMAIS de donnée personnelle : on y met des
  -- statuts, des clés de réglage, des rôles — pas des prénoms d'enfants ni
  -- des adresses.
  details jsonb,
  occurred_at timestamptz not null default now(),
  constraint admin_audit_log_action_not_blank check (length(btrim(action)) > 0)
);

create index admin_audit_log_recent_idx on public.admin_audit_log (occurred_at desc);
create index admin_audit_log_entity_idx
  on public.admin_audit_log (entity_type, entity_id, occurred_at desc);

comment on table public.admin_audit_log is
  'Qui a publié, archivé, réglé ou nommé quoi. Aucune donnée personnelle : des statuts et des clés.';

alter table public.admin_audit_log enable row level security;

-- Lecture `admin` seule, et AUCUNE écriture cliente : le journal est écrit par
-- des triggers en SECURITY DEFINER. Un journal qu'on peut modifier n'est pas
-- un journal.
grant select on public.admin_audit_log to authenticated;

create policy admin_audit_log_read_admin on public.admin_audit_log
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

create or replace function public.record_audit(
  p_action text,
  p_entity_type text,
  p_entity_id text,
  p_details jsonb default null
)
returns void
language sql
security definer
set search_path = ''
as $fn$
  insert into public.admin_audit_log (actor_id, action, entity_type, entity_id, details)
  values (auth.uid(), p_action, p_entity_type, p_entity_id, p_details)
$fn$;

revoke execute on function public.record_audit(text, text, text, jsonb)
  from public, anon, authenticated;

-- ------------------------------------------------- ce qui alimente le journal
-- APRÈS l'écriture, et seulement si elle a réussi : un journal qui
-- enregistrerait des tentatives refusées mélangerait ce qui s'est passé avec
-- ce que quelqu'un a essayé.
create or replace function public.audit_content_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_entity text := case tg_table_name
                     when 'exercises'    then 'exercise'
                     when 'texts'        then 'text'
                     when 'themes'       then 'theme'
                     when 'badges'       then 'badge'
                     when 'avatar_items' then 'avatar_item'
                     else tg_table_name
                   end;
  -- Par `to_jsonb` et non par `new.slug` : PL/pgSQL évalue les DEUX branches
  -- d'un CASE sur un record, et `new.slug` sur la table des exercices lève
  -- « record new has no field slug ». Le JSON, lui, rend NULL sans se plaindre.
  v_row jsonb := to_jsonb(new);
  v_id text := coalesce(
                 v_row ->> 'id',
                 v_row ->> 'slug',
                 v_row ->> 'code',
                 v_row ->> 'key'
               );
begin
  perform public.record_audit(
    'status_changed',
    v_entity,
    v_id,
    jsonb_build_object('from', old.status, 'to', new.status)
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_content_status() from public, anon, authenticated;

create trigger texts_audit_status
  after update of status on public.texts
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

create trigger exercises_audit_status
  after update of status on public.exercises
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

create trigger themes_audit_status
  after update of status on public.themes
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

create trigger badges_audit_status
  after update of status on public.badges
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

create trigger avatar_items_audit_status
  after update of status on public.avatar_items
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

create or replace function public.audit_setting_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform public.record_audit(
    'setting_changed',
    'app_setting',
    new.key,
    jsonb_build_object('from', old.value, 'to', new.value)
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_setting_change() from public, anon, authenticated;

create trigger app_settings_audit
  after update of value on public.app_settings
  for each row when (old.value is distinct from new.value)
  execute function public.audit_setting_change();

create or replace function public.audit_staff_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if tg_op = 'DELETE' then
    perform public.record_audit(
      'staff_role_revoked', 'staff_member', old.user_id::text,
      jsonb_build_object('role', old.role)
    );
    return null;
  end if;

  perform public.record_audit(
    case when tg_op = 'INSERT' then 'staff_role_granted' else 'staff_role_changed' end,
    'staff_member',
    new.user_id::text,
    case
      when tg_op = 'INSERT' then jsonb_build_object('role', new.role)
      else jsonb_build_object('from', old.role, 'to', new.role)
    end
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_staff_change() from public, anon, authenticated;

create trigger staff_members_audit
  after insert or update or delete on public.staff_members
  for each row execute function public.audit_staff_change();

create or replace function public.audit_legal_publication()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform public.record_audit(
    'legal_published',
    'legal_document',
    new.id::text,
    jsonb_build_object('doc_type', new.doc_type, 'version', new.version)
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_legal_publication() from public, anon, authenticated;

create trigger legal_documents_audit_publication
  after update of published_at on public.legal_documents
  for each row when (old.published_at is null and new.published_at is not null)
  execute function public.audit_legal_publication();

-- ================================ la validation des réglages, enfin factorisée
-- Trois phases de suite ont RECOPIÉ `app_settings_validate` en entier pour y
-- ajouter une clé : cent cinquante lignes de `if` dont une seule changeait. La
-- quatrième recopie serait la preuve qu'on a eu tort les trois premières fois.
--
-- Or les bornes existent déjà en données depuis la phase 3b : la colonne
-- `editor` porte la nature, le minimum, le maximum et les choix possibles.
-- C'est elle qui dessine le formulaire. Faire valider le trigger par la MÊME
-- description supprime la seconde source de vérité au lieu de la dupliquer une
-- fois de plus.
--
-- Ce n'est pas « faire confiance à des données » : `editor` n'est pas
-- modifiable par un client (le privilège de colonne a été retiré en 3b, et un
-- test pgTAP le vérifie). Elle est donc aussi fiable que du code, et elle a
-- l'avantage d'être lue par l'écran en même temps.
--
-- Conséquence voulue : une clé sans description est REFUSÉE. Ajouter un
-- réglage veut dire dire ce qu'il accepte — ce qui était déjà la règle, mais
-- qui n'était vérifié nulle part.
create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_editor  jsonb := new.editor;
  v_kind    text;
  v_number  numeric;
  v_text    text;
  v_role    text;
  v_options jsonb;
begin
  -- Une modification de valeur ne porte pas la description : on la relit.
  if v_editor is null then
    select s.editor into v_editor from public.app_settings as s where s.key = new.key;
  end if;

  if v_editor is null then
    raise exception 'Clé de réglage inconnue : %. Un réglage s''ajoute par migration, AVEC la description de son champ (colonne editor), pour que ses bornes soient écrites quelque part.', new.key
      using errcode = 'check_violation';
  end if;

  v_kind := v_editor ->> 'kind';
  v_options := v_editor -> 'options';

  -- ------------------------------------------------------------- entier borné
  if v_kind = 'int' then
    if jsonb_typeof(new.value) <> 'number' then
      raise exception '% doit être un nombre.', new.key using errcode = 'check_violation';
    end if;

    v_number := (new.value #>> '{}')::numeric;

    if v_number <> floor(v_number) then
      raise exception '% doit être un entier.', new.key using errcode = 'check_violation';
    end if;

    if v_editor ? 'min' and v_number < (v_editor ->> 'min')::numeric then
      raise exception '% doit valoir au moins %.', new.key, v_editor ->> 'min'
        using errcode = 'check_violation';
    end if;

    if v_editor ? 'max' and v_number > (v_editor ->> 'max')::numeric then
      raise exception '% doit valoir au plus %.', new.key, v_editor ->> 'max'
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  -- ---------------------------------------------------------------- booléen
  if v_kind = 'bool' then
    if jsonb_typeof(new.value) <> 'boolean' then
      raise exception '% doit valoir true ou false.', new.key using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- --------------------------------------------------------- choix fermé
  if v_kind = 'enum' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string'
       or v_options is null
       or not (v_options ? v_text) then
      raise exception '% doit valoir l''une des valeurs prévues (%).',
        new.key, coalesce(v_options #>> '{}', '')
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- ------------------------------------------------------------------ texte
  if v_kind = 'text' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or length(btrim(coalesce(v_text, ''))) = 0 then
      raise exception '% doit être un texte non vide.', new.key
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- -------------------------------------------------------- liste de rôles
  if v_kind = 'roles' then
    if jsonb_typeof(new.value) <> 'array' or jsonb_array_length(new.value) = 0 then
      raise exception '% doit être un tableau de rôles non vide.', new.key
        using errcode = 'check_violation';
    end if;

    for v_role in select jsonb_array_elements_text(new.value) loop
      if v_options is null or not (v_options ? v_role) then
        raise exception 'Rôle inconnu ou non proposé dans % : %.', new.key, v_role
          using errcode = 'check_violation';
      end if;
    end loop;

    -- `admin` est obligatoire dans toute liste de droits : une liste qui
    -- l'exclurait fermerait la porte à celui qui pourrait la rouvrir.
    if not (new.value ? 'admin') then
      raise exception '% doit contenir "admin" : sinon plus personne ne peut rouvrir ce droit.', new.key
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  raise exception 'Nature de réglage inconnue pour % : %.', new.key, coalesce(v_kind, 'aucune')
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

-- ------------------------------------------------------- conservation
insert into public.app_settings (key, value, description, editor) values
  ('admin_audit_keep_days', '365',
   'Jours de conservation du journal d''audit. En dessous de 90, une enquête sur un incident ancien devient impossible.',
   '{"kind":"int","min":90,"max":3650,"group":"conservation"}')
on conflict (key) do nothing;

create or replace function public.purge_admin_audit_log()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_days integer := public.app_setting_int('admin_audit_keep_days', 365);
  v_deleted integer;
begin
  -- `now()` et non `app_now` : une durée de conservation est globale et
  -- opposable, elle ne se décale pas pour un compte de test. Même
  -- raisonnement que l'ADR 0005.
  delete from public.admin_audit_log
   where occurred_at < now() - make_interval(days => v_days);

  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$fn$;

revoke execute on function public.purge_admin_audit_log() from public, anon, authenticated;

select cron.schedule(
  'overlearn-purge-admin-audit-log',
  '52 3 * * *',
  $cron$select public.purge_admin_audit_log()$cron$
);

-- ========================================================= l'équipe
-- Lister les membres demande de joindre `auth.users`, hors de portée d'un
-- client. D'où cette fonction : elle rend l'adresse électronique d'un COLLÈGUE,
-- pas celle d'un client, et seulement à un administrateur.
create or replace function public.staff_list()
returns table (user_id uuid, email text, role public.staff_role, since timestamptz)
language sql
stable
security definer
set search_path = ''
as $fn$
  select s.user_id, u.email::text, s.role, s.created_at
    from public.staff_members as s
    join auth.users as u on u.id = s.user_id
   where public.is_staff(array['admin']::public.staff_role[])
   order by s.role, u.email
$fn$;

comment on function public.staff_list is
  'Membres de l''équipe avec leur adresse. Réservée aux administrateurs : la clause WHERE le vérifie.';

revoke execute on function public.staff_list() from public, anon;
grant execute on function public.staff_list() to authenticated;

/**
 * NOMMER PAR ADRESSE, ET SEULEMENT UN COMPTE QUI EXISTE.
 *
 * On ne crée pas de compte à la place de quelqu'un : la personne s'inscrit
 * elle-même, choisit son mot de passe, et on lui donne ensuite un rôle. Créer
 * le compte pour elle voudrait dire choisir son mot de passe, donc le
 * connaître.
 */
create or replace function public.grant_staff_role(p_email text, p_role public.staff_role)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user_id uuid;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seule l''administration nomme un membre de l''équipe.'
      using errcode = 'OL032';
  end if;

  select u.id into v_user_id
    from auth.users as u
   where lower(u.email) = lower(btrim(p_email))
   limit 1;

  if v_user_id is null then
    raise exception 'Aucun compte avec cette adresse. La personne doit d''abord s''inscrire.'
      using errcode = 'OL040';
  end if;

  insert into public.staff_members (user_id, role)
  values (v_user_id, p_role)
  on conflict (user_id) do update set role = excluded.role;

  return v_user_id;
end;
$fn$;

comment on function public.grant_staff_role is
  'Donne un rôle à un compte EXISTANT, par adresse. On ne crée pas de compte à la place de quelqu''un.';

revoke execute on function public.grant_staff_role(text, public.staff_role) from public, anon;
grant execute on function public.grant_staff_role(text, public.staff_role) to authenticated;

create or replace function public.revoke_staff_role(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seule l''administration retire un rôle.' using errcode = 'OL032';
  end if;

  -- Le garde-fou du dernier administrateur (phase 0) s'applique : il lève
  -- `restrict_violation` et c'est très bien — un dernier admin doit nommer
  -- son successeur avant de se retirer.
  delete from public.staff_members where user_id = p_user_id;

  if not found then
    raise exception 'Ce compte n''a pas de rôle.' using errcode = 'OL034';
  end if;
end;
$fn$;

revoke execute on function public.revoke_staff_role(uuid) from public, anon;
grant execute on function public.revoke_staff_role(uuid) to authenticated;

-- ========================================================= l'assistance
/**
 * CHERCHER UN COMPTE FAMILLE POUR L'AIDER.
 *
 * Ce que cette fonction rend, et ce qu'elle ne rend pas, est le cœur du sujet.
 *
 * ELLE REND : l'état du compte — consentement à jour, abonnement, nombre
 * d'enfants, prénoms et niveaux. C'est ce qu'il faut pour répondre à « mon
 * abonnement ne marche pas » ou « mon enfant ne voit pas ses exercices ».
 *
 * ELLE NE REND PAS : les réponses de l'enfant, ses tentatives, ses messages,
 * son avatar. L'assistance n'a aucune raison de lire le travail d'un enfant,
 * et le `CLAUDE.md` est clair : données enfant collectées, prénom et niveau
 * scolaire, rien d'autre. Ici on ne collecte rien de plus, et on n'en montre
 * pas plus.
 *
 * Recherche par adresse EXACTE, pas par fragment : une recherche par morceau
 * laisserait parcourir la base des clients, ce qui n'est pas de l'assistance.
 */
create or replace function public.find_family(p_email text)
returns jsonb
language plpgsql
-- VOLATILE, et c'est important : cette fonction ÉCRIT (elle inscrit la
-- consultation au journal). Déclarée `stable`, PostgREST l'exposerait en GET
-- et l'exécuterait dans une transaction en LECTURE SEULE : l'insertion
-- échouerait, la fonction rendrait une erreur, et l'écran afficherait « aucun
-- compte avec cette adresse » sur un compte qui existe. C'est un test de bout
-- en bout qui l'a montré — en SQL, la même fonction marchait.
volatile
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_result jsonb;
begin
  if not public.is_staff(array['admin', 'support']::public.staff_role[]) then
    raise exception 'Réservé à l''assistance et à l''administration.' using errcode = 'OL033';
  end if;

  select u.id into v_parent_id
    from auth.users as u
   where lower(u.email) = lower(btrim(p_email))
   limit 1;

  if v_parent_id is null then
    return null;
  end if;

  select jsonb_build_object(
      'parent_id', p.id,
      'display_name', p.display_name,
      'locale', p.locale,
      'is_test_account', p.is_test_account,
      'created_at', p.created_at,
      'consent_is_current', public.consent_is_current(p.id),
      'subscription_status', coalesce(
        (select s.status::text from public.subscriptions as s where s.parent_id = p.id),
        'none'
      ),
      'children', coalesce(
        (
          select jsonb_agg(
                   jsonb_build_object('first_name', c.first_name, 'level_code', c.level_code)
                   order by c.created_at
                 )
            from public.children as c
           where c.parent_id = p.id
        ),
        '[]'::jsonb
      )
    )
    into v_result
    from public.parents as p
   where p.id = v_parent_id;

  -- La consultation d'un compte client est elle-même un geste tracé : savoir
  -- QUI a regardé QUEL dossier est le minimum quand il s'agit de familles.
  perform public.record_audit('family_viewed', 'parent', v_parent_id::text, null);

  return v_result;
end;
$fn$;

comment on function public.find_family is
  'État d''un compte famille, par adresse exacte. Prénom et niveau des enfants, rien de leur travail. La consultation est tracée.';

revoke execute on function public.find_family(text) from public, anon;
grant execute on function public.find_family(text) to authenticated;
