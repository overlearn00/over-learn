-- PILOTAGE PAR AÏDA (phase 3b) : textes d'interface, réglages, textes légaux.
--
-- Trois manques, trois raisons de les combler maintenant.
--
-- 1. LES TEXTES D'INTERFACE N'AVAIENT PAS D'HISTORIQUE. `ui_strings` est la
--    table la plus exposée du produit : une faute de frappe sur
--    « Valider ma réponse » se voit par tous les enfants, et une correction
--    maladroite peut vider un libellé. Le contenu pédagogique a un historique
--    depuis la phase 0 ; les textes d'interface, non. C'était l'inverse du bon
--    sens, puisque ce sont eux qu'on corrige le plus souvent.
--
-- 2. LES RÉGLAGES N'AVAIENT PAS DE DESCRIPTION LISIBLE PAR UN FORMULAIRE. Les
--    bornes sont vérifiées par trigger depuis la phase 1, mais elles ne sont
--    écrites qu'en SQL. Un écran de réglages devait donc les recopier — et
--    diverger au premier changement. On les publie ici, en données.
--
-- 3. UN TEXTE LÉGAL PUBLIÉ POUVAIT ÊTRE RÉÉCRIT. Un consentement enregistre la
--    VERSION acceptée. Si le corps de cette version change après coup, la
--    trace de consentement ne prouve plus rien : le parent a accepté un texte
--    qui n'existe plus. C'est la seule immutabilité juridiquement nécessaire
--    du produit.

-- ===================================== 1. historique des textes d'interface
create table public.ui_string_revisions (
  id uuid primary key default extensions.gen_random_uuid(),
  key text not null,
  lang text not null,
  revision integer not null,
  -- La valeur AVANT modification, et NULL quand la ligne vient d'être créée.
  -- Distinguer « c'était vide » de « cela n'existait pas » compte : le premier
  -- cas est une correction, le second une création.
  previous_value text,
  changed_by uuid references auth.users (id) on delete set null,
  changed_at timestamptz not null default now(),
  constraint ui_string_revisions_unique unique (key, lang, revision)
);

create index ui_string_revisions_lookup_idx
  on public.ui_string_revisions (key, lang, revision desc);

create or replace function public.record_ui_string_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_next integer;
begin
  select coalesce(max(r.revision), 0) + 1
    into v_next
    from public.ui_string_revisions as r
   where r.key = old.key and r.lang = old.lang;

  insert into public.ui_string_revisions (key, lang, revision, previous_value, changed_by)
  values (old.key, old.lang, v_next, old.value, auth.uid());

  return new;
end;
$fn$;

-- AFTER et non BEFORE : on n'enregistre une révision que si la modification a
-- réellement eu lieu.
create trigger ui_strings_record_revision
  after update on public.ui_strings
  for each row
  when (old.value is distinct from new.value)
  execute function public.record_ui_string_revision();

alter table public.ui_string_revisions enable row level security;

grant select on public.ui_string_revisions to authenticated;

create policy ui_string_revisions_read_staff on public.ui_string_revisions
  for select to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]));

revoke execute on function public.record_ui_string_revision() from public, anon, authenticated;

-- ------------------------------------------- qui modifie les textes, et purge
create or replace function public.ui_strings_role_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- Les migrations et le seed écrivent sans `auth.uid()` : c'est ainsi que les
  -- textes de référence sont livrés.
  if auth.uid() is null then
    return new;
  end if;

  if not public.is_staff(
       public.app_setting_roles(
         'ui_strings_edit_roles',
         array['admin', 'editor']::public.staff_role[]
       )
     ) then
    raise exception 'Votre rôle ne permet pas de modifier les textes d''interface.'
      using errcode = 'OL036';
  end if;

  return new;
end;
$fn$;

create trigger ui_strings_role_guard
  before insert or update or delete on public.ui_strings
  for each row execute function public.ui_strings_role_guard();

revoke execute on function public.ui_strings_role_guard() from public, anon, authenticated;

-- Les traductions manquantes, pour que l'écran les montre au lieu de les
-- laisser découvrir par un enfant qui lit en anglais.
create or replace function public.ui_strings_missing(p_lang text)
returns table (key text, french text)
language sql
stable
security definer
set search_path = ''
as $fn$
  select fr.key, fr.value
    from public.ui_strings as fr
   where fr.lang = 'fr'
     and not exists (
       select 1 from public.ui_strings as other
        where other.key = fr.key and other.lang = p_lang
     )
   order by fr.key
$fn$;

comment on function public.ui_strings_missing is
  'Clés présentes en français et absentes dans la langue demandée.';

revoke execute on function public.ui_strings_missing(text) from public, anon;
grant execute on function public.ui_strings_missing(text) to authenticated;

create or replace function public.purge_ui_string_revisions()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_keep integer := public.app_setting_int('content_revisions_keep', 50);
  v_deleted integer;
begin
  with classees as (
    select r.id,
           row_number() over (partition by r.key, r.lang order by r.revision desc) as rang
      from public.ui_string_revisions as r
  )
  delete from public.ui_string_revisions as r
   where r.id in (select c.id from classees as c where c.rang > v_keep);

  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$fn$;

revoke execute on function public.purge_ui_string_revisions() from public, anon, authenticated;

select cron.schedule(
  'overlearn-purge-ui-string-revisions',
  '47 3 * * *',
  $cron$select public.purge_ui_string_revisions()$cron$
);

-- ===================================== 2. les réglages se décrivent eux-mêmes
-- Sans cette colonne, l'écran de réglages devrait savoir que
-- `attempts_max_tries_per_item` est un entier entre 1 et 5. Il le recopierait
-- du SQL, et le jour où la borne bouge, l'écran mentirait — ou refuserait une
-- valeur que la base accepte.
alter table public.app_settings
  add column editor jsonb;

comment on column public.app_settings.editor is
  'Description du champ pour le formulaire d''administration : nature, bornes, choix. Les bornes qui comptent restent celles du trigger de validation.';

alter table public.app_settings
  add constraint app_settings_editor_is_object
  check (editor is null or jsonb_typeof(editor) = 'object');

-- Un admin règle les valeurs ; la DESCRIPTION du champ, elle, suit le code et
-- se livre par migration. L'ouvrir à l'écriture permettrait de s'inventer des
-- bornes plus larges que celles du trigger, ou de masquer un réglage.
--
-- ATTENTION au piège : `revoke update (editor)` seul ne retire RIEN tant que
-- le privilège UPDATE existe au niveau de la TABLE — il couvre déjà toutes les
-- colonnes, présentes et futures. Il faut donc retirer le privilège de table,
-- puis le redonner colonne par colonne.
revoke update on public.app_settings from authenticated;
grant update (value, description) on public.app_settings to authenticated;

update public.app_settings set editor = v.editor
  from (values
    ('max_children_per_account', '{"kind":"int","min":1,"max":12,"group":"famille"}'::jsonb),
    ('attempts_max_tries_per_item', '{"kind":"int","min":1,"max":5,"group":"exercices"}'),
    ('attempts_hint_counts_as_correct', '{"kind":"bool","group":"exercices"}'),
    ('attempts_show_timer_to_child', '{"kind":"bool","group":"exercices"}'),
    ('attempts_abandon_after_minutes', '{"kind":"int","min":1,"max":120,"group":"exercices"}'),
    ('attempts_parent_visibility',
     '{"kind":"enum","options":["aggregate","detail"],"group":"suivi"}'),
    ('attempts_raw_retention_months', '{"kind":"int","min":1,"max":60,"group":"conservation"}'),
    ('placement_items_per_subject', '{"kind":"int","min":4,"max":40,"group":"positionnement"}'),
    ('placement_mastery_threshold_pct', '{"kind":"int","min":50,"max":95,"group":"positionnement"}'),
    ('notifications_quiet_hours_start', '{"kind":"int","min":0,"max":23,"group":"notifications"}'),
    ('notifications_quiet_hours_end', '{"kind":"int","min":0,"max":23,"group":"notifications"}'),
    ('notifications_max_per_week', '{"kind":"int","min":0,"max":14,"group":"notifications"}'),
    ('avatar_unlock_mode', '{"kind":"enum","options":["badge","free"],"group":"avatar"}'),
    ('subscription_trial_days', '{"kind":"int","min":0,"max":60,"group":"abonnement"}'),
    ('subscription_tier_child_count', '{"kind":"int","min":1,"max":12,"group":"abonnement"}'),
    ('subscription_expiry_behavior',
     '{"kind":"enum","options":["read_only","blocked"],"group":"abonnement"}'),
    -- Volontairement NON éditable depuis l'écran : une clé de tarif Stripe mal
    -- saisie casse le paiement sans message clair. Elle se change en même
    -- temps qu'un geste dans Stripe, donc par quelqu'un qui est dans Stripe.
    ('subscription_price_lookup_key', '{"kind":"text","readonly":true,"group":"abonnement"}'),
    ('content_review_required', '{"kind":"bool","group":"contenu"}'),
    ('content_publish_roles',
     '{"kind":"roles","options":["admin","editor"],"group":"contenu"}'),
    ('content_archive_roles',
     '{"kind":"roles","options":["admin","editor"],"group":"contenu"}'),
    ('content_revisions_keep', '{"kind":"int","min":5,"max":500,"group":"contenu"}')
  ) as v(key, editor)
 where public.app_settings.key = v.key;

-- Validation élargie : la clé de la phase 3b rejoint les listes de rôles.
create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_number numeric;
  v_text   text;
  v_role   text;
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
    'subscription_tier_child_count',
    'content_revisions_keep'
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

    if new.key = 'subscription_trial_days' and v_number not between 0 and 60 then
      raise exception 'subscription_trial_days doit être un entier entre 0 et 60.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'subscription_tier_child_count' and v_number not between 1 and 12 then
      raise exception 'subscription_tier_child_count doit être un entier entre 1 et 12.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'content_revisions_keep' and v_number not between 5 and 500 then
      raise exception 'content_revisions_keep doit être un entier entre 5 et 500.'
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  if new.key in (
    'attempts_hint_counts_as_correct',
    'attempts_show_timer_to_child',
    'content_review_required'
  ) then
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

  if new.key in ('content_publish_roles', 'content_archive_roles', 'ui_strings_edit_roles') then
    if jsonb_typeof(new.value) <> 'array' or jsonb_array_length(new.value) = 0 then
      raise exception '% doit être un tableau de rôles non vide.', new.key
        using errcode = 'check_violation';
    end if;

    for v_role in select jsonb_array_elements_text(new.value) loop
      if v_role not in ('admin', 'editor', 'tutor', 'support') then
        raise exception 'Rôle inconnu dans % : %.', new.key, v_role
          using errcode = 'check_violation';
      end if;
    end loop;

    -- `admin` est obligatoire dans chaque liste : une liste qui l'exclurait
    -- fermerait la porte à celui qui pourrait la rouvrir.
    if not (new.value ? 'admin') then
      raise exception '% doit contenir "admin" : sinon plus personne ne peut rouvrir ce droit.', new.key
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  raise exception 'Clé de réglage inconnue : %. L''ajouter demande une migration, pour que la règle soit écrite.', new.key
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

-- Le nouveau réglage de la phase 3b, APRÈS la validation élargie : insérée
-- avant, la clé serait encore inconnue et la migration échouerait.
insert into public.app_settings (key, value, description, editor) values
  ('ui_strings_edit_roles', '["admin", "editor"]',
   'Rôles autorisés à modifier les textes d''interface. Doit contenir "admin".',
   '{"kind":"roles","options":["admin","editor"],"group":"contenu"}')
on conflict (key) do nothing;


-- ===================================== 3. un texte légal publié est figé
-- Un consentement enregistre la version acceptée. Si le corps de cette version
-- change ensuite, la trace ne prouve plus rien. Corriger un texte publié veut
-- donc dire : créer une NOUVELLE version, et la publier.
create or replace function public.legal_documents_immutable_once_published()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if old.published_at is null then
    return new;
  end if;

  if new.doc_type is distinct from old.doc_type
     or new.version is distinct from old.version
     or new.title is distinct from old.title
     or new.body is distinct from old.body then
    raise exception 'Un texte légal publié ne se réécrit pas : créer une nouvelle version.'
      using errcode = 'OL037';
  end if;

  -- Dépublier non plus : des consentements désignent cette version.
  if new.published_at is null then
    raise exception 'Un texte légal publié ne se dépublie pas : des consentements le désignent.'
      using errcode = 'OL037';
  end if;

  return new;
end;
$fn$;

create trigger legal_documents_immutable_once_published
  before update on public.legal_documents
  for each row execute function public.legal_documents_immutable_once_published();

revoke execute on function public.legal_documents_immutable_once_published()
  from public, anon, authenticated;

-- Publier est un geste nommé, pas une écriture de colonne. La date vient de
-- l'horloge RÉELLE et non d'`app_now` : une publication de CGU est GLOBALE, et
-- un compte de test décalé ne doit pas voir un texte non encore publié. Même
-- raisonnement que l'ADR 0005.
create or replace function public.publish_legal_document(p_id uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_published timestamptz;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seule l''administration publie un texte légal.' using errcode = 'OL032';
  end if;

  update public.legal_documents
     set published_at = now()
   where id = p_id and published_at is null
   returning published_at into v_published;

  if v_published is null then
    raise exception 'Texte légal introuvable, ou déjà publié.' using errcode = 'OL034';
  end if;

  return v_published;
end;
$fn$;

comment on function public.publish_legal_document is
  'Publie une version de CGU ou de politique de confidentialité. Irréversible : des consentements la désigneront.';

revoke execute on function public.publish_legal_document(uuid) from public, anon;
grant execute on function public.publish_legal_document(uuid) to authenticated;

-- ===================================== 4. les pièces d'avatar suivent le flux
-- Oubli de la phase 3a : la garde de statut couvrait `texts`, `exercises`,
-- `themes` et `badges`, mais pas `avatar_items`. Une pièce pouvait donc passer
-- d'archivée à publiée en un coup, et un éditeur pouvait l'archiver. Elle a un
-- `content_status` comme les autres : elle suit la même règle.
create or replace function public.content_publish_blocker(p_entity text, p_row jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if p_entity = 'exercise' then
    if coalesce(btrim(p_row #>> '{content,fr,prompt}'), '') = '' then
      return 'consigne française vide';
    end if;

    if coalesce(btrim(p_row #>> '{content,fr,explanation}'), '') = '' then
      return 'explication française vide';
    end if;

    if (p_row ->> 'type') = 'comprehension'
       and not exists (
         select 1 from public.texts as t
          where t.id = (p_row ->> 'text_id')::uuid
            and t.status = 'published'
       ) then
      return 'le texte rattaché n''est pas publié';
    end if;

    return null;
  end if;

  if p_entity = 'text' then
    if coalesce(btrim(p_row #>> '{title,fr}'), '') = '' then
      return 'titre français vide';
    end if;

    if coalesce(btrim(p_row #>> '{body,fr}'), '') = '' then
      return 'corps français vide';
    end if;

    if not exists (
      select 1 from public.themes as th
       where th.slug = p_row ->> 'theme_slug'
         and th.status = 'published'
         and th.is_active
    ) then
      return 'le thème n''est pas publié';
    end if;

    return null;
  end if;

  if p_entity = 'theme' then
    if coalesce(btrim(p_row #>> '{label,fr}'), '') = '' then
      return 'libellé français vide';
    end if;
    return null;
  end if;

  if p_entity = 'badge' then
    if coalesce(btrim(p_row #>> '{label,fr}'), '') = '' then
      return 'libellé français vide';
    end if;

    if coalesce(btrim(p_row #>> '{description,fr}'), '') = '' then
      return 'description française vide';
    end if;

    if p_row -> 'rule' is null or jsonb_typeof(p_row -> 'rule') = 'null' then
      return 'règle d''attribution manquante';
    end if;

    return null;
  end if;

  -- NOUVEAU : une pièce d'avatar.
  if p_entity = 'avatar_item' then
    if coalesce(btrim(p_row #>> '{label,fr}'), '') = '' then
      return 'libellé français vide';
    end if;

    -- Sans forme, la pièce ne se dessine pas : l'enfant la débloquerait et ne
    -- verrait rien changer.
    if coalesce(btrim(p_row ->> 'shape_key'), '') = '' then
      return 'forme manquante';
    end if;

    -- Un badge de déblocage non publié rendrait la pièce inatteignable.
    if p_row ->> 'unlock_badge_code' is not null
       and not exists (
         select 1 from public.badges as b
          where b.code = p_row ->> 'unlock_badge_code'
            and b.status = 'published'
       ) then
      return 'le badge qui la débloque n''est pas publié';
    end if;

    return null;
  end if;

  return null;
end;
$fn$;

-- `content_status_guard` reconnaît déjà la table par son nom : il suffit de
-- lui ajouter la correspondance et le trigger.
create or replace function public.content_status_guard()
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
  v_old public.content_status := case when tg_op = 'UPDATE' then old.status else null end;
  v_review_required boolean := public.app_setting_bool('content_review_required', false);
  v_reason text;
  v_legal boolean;
begin
  if tg_op = 'UPDATE' and v_old = new.status then
    return new;
  end if;

  if tg_op = 'UPDATE' then
    v_legal := (v_old = 'draft'     and new.status = 'review')
            or (v_old = 'draft'     and new.status = 'published' and not v_review_required)
            or (v_old = 'review'    and new.status in ('published', 'draft'))
            or (v_old = 'published' and new.status in ('draft', 'archived'))
            or (v_old = 'archived'  and new.status = 'draft');

    if not v_legal then
      raise exception 'Passage de % à % interdit sur %.', v_old, new.status, v_entity
        using errcode = 'OL030';
    end if;
  end if;

  if auth.uid() is not null then
    if new.status = 'published'
       and not public.is_staff(
         public.app_setting_roles(
           'content_publish_roles',
           array['admin', 'editor']::public.staff_role[]
         )
       ) then
      raise exception 'Votre rôle ne permet pas de publier.' using errcode = 'OL032';
    end if;

    if new.status = 'archived'
       and not public.is_staff(
         public.app_setting_roles(
           'content_archive_roles',
           array['admin']::public.staff_role[]
         )
       ) then
      raise exception 'Votre rôle ne permet pas d''archiver.' using errcode = 'OL032';
    end if;
  end if;

  if new.status = 'published' then
    v_reason := public.content_publish_blocker(v_entity, to_jsonb(new));
    if v_reason is not null then
      raise exception 'Publication impossible : %.', v_reason using errcode = 'OL031';
    end if;
  end if;

  return new;
end;
$fn$;

revoke execute on function public.content_status_guard() from public, anon, authenticated;

create trigger avatar_items_content_status_guard
  before insert or update on public.avatar_items
  for each row execute function public.content_status_guard();

-- `content_publish_check` doit connaître la nouvelle table, sinon l'écran ne
-- peut pas annoncer le motif avant le clic.
create or replace function public.content_publish_check(p_entity text, p_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if p_entity = 'exercise' then
    select to_jsonb(e) into v_row from public.exercises as e where e.id = p_id::uuid;
  elsif p_entity = 'text' then
    select to_jsonb(t) into v_row from public.texts as t where t.id = p_id::uuid;
  elsif p_entity = 'theme' then
    select to_jsonb(th) into v_row from public.themes as th where th.slug = p_id;
  elsif p_entity = 'badge' then
    select to_jsonb(b) into v_row from public.badges as b where b.code = p_id;
  elsif p_entity = 'avatar_item' then
    select to_jsonb(a) into v_row from public.avatar_items as a where a.key = p_id;
  else
    raise exception 'Type d''élément inconnu : %.', p_entity using errcode = 'OL035';
  end if;

  if v_row is null then
    raise exception 'Élément introuvable.' using errcode = 'OL034';
  end if;

  return public.content_publish_blocker(p_entity, v_row);
end;
$fn$;

revoke execute on function public.content_publish_check(text, text) from public, anon;
grant execute on function public.content_publish_check(text, text) to authenticated;

revoke execute on function public.content_publish_blocker(text, jsonb) from public, anon;
grant execute on function public.content_publish_blocker(text, jsonb) to authenticated;
