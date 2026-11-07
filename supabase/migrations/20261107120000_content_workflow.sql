-- FLUX DE PUBLICATION DU CONTENU (phase 3a).
--
-- Ce qui existait déjà : les statuts `draft` / `review` / `published` /
-- `archived`, les politiques RLS qui réservent l'écriture à `admin` et
-- `editor`, et `content_revisions` qui garde une photo de chaque ligne avant
-- modification.
--
-- Ce qui manquait, et que personne ne voyait manquer :
--
--   1. AUCUNE TRANSITION N'ÉTAIT CONTRÔLÉE. `archived` → `published` passait,
--      `draft` → `archived` aussi. Un statut qui accepte n'importe quel saut
--      n'est pas un flux de travail, c'est une colonne de texte.
--
--   2. ON POUVAIT PUBLIER UN EXERCICE INCOMPLET. Le schéma JSON exige une
--      explication, mais une chaîne de deux espaces le satisfait. Or le produit
--      vérifie la compréhension : une bonne réponse sans explication n'apprend
--      rien. Pire, un exercice de compréhension pouvait être publié alors que
--      son texte restait en brouillon — l'enfant aurait lu une question sur un
--      texte invisible.
--
--   3. TOUT ÉDITEUR POUVAIT ARCHIVER. Retirer un contenu du produit est un
--      geste plus lourd que le corriger.
--
-- Qui publie, qui archive, et si la relecture est obligatoire sont des
-- RÉGLAGES, pas des constantes : Aïda doit pouvoir resserrer ou desserrer
-- cela sans migration.

-- ========================================================= réglages
-- Les rôles sont stockés en tableau JSON et non en texte à virgules : une
-- liste est une liste, et la validation peut alors vérifier chaque élément
-- contre l'énumération `staff_role`.
create or replace function public.app_setting_roles(
  p_key text,
  p_default public.staff_role[]
)
returns public.staff_role[]
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (
      select array_agg(r.role_text::public.staff_role)
        from public.app_settings as s,
             lateral jsonb_array_elements_text(s.value) as r(role_text)
       where s.key = p_key
    ),
    p_default
  )
$fn$;

comment on function public.app_setting_roles is
  'Réglage « liste de rôles », avec repli. Utilisé par la garde de publication.';

revoke execute on function public.app_setting_roles(text, public.staff_role[])
  from public, anon, authenticated;

-- Validation élargie. Reprend l'intégralité des clés connues : cette fonction
-- est redéfinie en entier à chaque phase, et en oublier une la rendrait
-- soudain « inconnue », donc refusée.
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

    -- Moins de cinq révisions rendrait l'historique décoratif ; au-delà de
    -- cinq cents, la table grossit sans que personne ne remonte si loin.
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

  -- --------------------------------------------------------- listes de rôles
  if new.key in ('content_publish_roles', 'content_archive_roles') then
    if jsonb_typeof(new.value) <> 'array' or jsonb_array_length(new.value) = 0 then
      raise exception '% doit être un tableau de rôles non vide.', new.key
        using errcode = 'check_violation';
    end if;

    -- Une liste vide fermerait la publication à tout le monde, y compris aux
    -- administrateurs : plus personne ne pourrait la rouvrir par l'interface.
    for v_role in select jsonb_array_elements_text(new.value) loop
      if v_role not in ('admin', 'editor', 'tutor', 'support') then
        raise exception 'Rôle inconnu dans % : %.', new.key, v_role
          using errcode = 'check_violation';
      end if;
    end loop;

    if new.key = 'content_publish_roles'
       and not (new.value ? 'admin') then
      raise exception 'content_publish_roles doit contenir "admin" : sinon personne ne peut plus rien publier.'
        using errcode = 'check_violation';
    end if;

    if new.key = 'content_archive_roles'
       and not (new.value ? 'admin') then
      raise exception 'content_archive_roles doit contenir "admin".'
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
  -- Faux par défaut : aujourd'hui l'équipe éditoriale, c'est Aïda. Lui imposer
  -- de se relire elle-même en passant par `review` ajouterait un clic sans
  -- ajouter un relecteur. Le jour où quelqu'un la rejoint, ce réglage passe à
  -- true et le passage par la relecture devient obligatoire.
  ('content_review_required', 'false',
   'Relecture obligatoire : interdit le passage direct de brouillon à publié.'),

  ('content_publish_roles', '["admin", "editor"]',
   'Rôles autorisés à publier du contenu. Doit contenir "admin".'),

  -- Archiver retire un contenu du produit. Plus lourd que le corriger, donc
  -- réservé par défaut à l'administration.
  ('content_archive_roles', '["admin"]',
   'Rôles autorisés à archiver du contenu. Doit contenir "admin".'),

  ('content_revisions_keep', '50',
   'Révisions conservées par élément. Les plus anciennes sont purgées chaque nuit.')
on conflict (key) do nothing;

-- ========================================== ce qui empêche de publier
-- Rend la RAISON, pas un booléen : « non publiable » sans motif obligerait
-- Aïda à deviner ce qui manque.
create or replace function public.content_publish_blocker(p_entity text, p_row jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if p_entity = 'exercise' then
    -- Le schéma JSON exige la clé ; il n'exige pas qu'elle dise quelque chose.
    if coalesce(btrim(p_row #>> '{content,fr,prompt}'), '') = '' then
      return 'consigne française vide';
    end if;

    if coalesce(btrim(p_row #>> '{content,fr,explanation}'), '') = '' then
      return 'explication française vide';
    end if;

    -- Un exercice de compréhension publié dont le texte reste en brouillon
    -- poserait une question sur un texte que l'enfant ne peut pas lire.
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

    -- Un texte publié sous un thème non publié n'apparaît nulle part : il
    -- serait « en ligne » et introuvable.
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

    -- Un badge sans règle ne peut être gagné par personne. Le publier, c'est
    -- afficher une récompense inatteignable.
    if p_row -> 'rule' is null or jsonb_typeof(p_row -> 'rule') = 'null' then
      return 'règle d''attribution manquante';
    end if;

    return null;
  end if;

  return null;
end;
$fn$;

comment on function public.content_publish_blocker is
  'Raison qui empêche de publier cet élément, ou NULL. Rend un motif lisible, pas un booléen.';

revoke execute on function public.content_publish_blocker(text, jsonb) from public, anon;
grant execute on function public.content_publish_blocker(text, jsonb) to authenticated;

-- Même contrôle, mais sur un élément déjà en base : l'administration doit
-- pouvoir dire « ce brouillon n'est pas publiable, et voici pourquoi » AVANT
-- que l'éditeur clique. Un refus découvert au clic est un refus mal expliqué.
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
  else
    raise exception 'Type d''élément inconnu : %.', p_entity using errcode = 'OL035';
  end if;

  if v_row is null then
    raise exception 'Élément introuvable.' using errcode = 'OL034';
  end if;

  return public.content_publish_blocker(p_entity, v_row);
end;
$fn$;

comment on function public.content_publish_check is
  'Raison qui empêche de publier cet élément de la base, ou NULL. Réservée à l''équipe éditoriale.';

revoke execute on function public.content_publish_check(text, text) from public, anon;
grant execute on function public.content_publish_check(text, text) to authenticated;

-- ========================================== la garde de transition
create or replace function public.content_status_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_entity text := case tg_table_name
                     when 'exercises' then 'exercise'
                     when 'texts'     then 'text'
                     when 'themes'    then 'theme'
                     when 'badges'    then 'badge'
                     else tg_table_name
                   end;
  v_old public.content_status := case when tg_op = 'UPDATE' then old.status else null end;
  v_review_required boolean := public.app_setting_bool('content_review_required', false);
  v_reason text;
  v_legal boolean;
begin
  -- Une modification de contenu sans changement de statut ne passe pas par
  -- cette garde : corriger une faute dans un exercice publié doit rester
  -- immédiat.
  if tg_op = 'UPDATE' and v_old = new.status then
    return new;
  end if;

  -- ------------------------------------------------------ 1. transition légale
  if tg_op = 'UPDATE' then
    v_legal := (v_old = 'draft'     and new.status = 'review')
            or (v_old = 'draft'     and new.status = 'published' and not v_review_required)
            or (v_old = 'review'    and new.status in ('published', 'draft'))
            -- Dépublier vers `draft` est volontairement permis : retirer tout
            -- de suite une erreur vue en production est plus urgent que de
            -- respecter un sens de circulation.
            or (v_old = 'published'  and new.status in ('draft', 'archived'))
            or (v_old = 'archived'   and new.status = 'draft');

    if not v_legal then
      raise exception 'Passage de % à % interdit sur %.', v_old, new.status, v_entity
        using errcode = 'OL030';
    end if;
  end if;

  -- ------------------------------------------------------------- 2. le rôle
  -- Seulement pour un client identifié : les migrations et le seed tournent
  -- sans `auth.uid()`, et c'est ainsi qu'un contenu de référence est livré.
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

  -- -------------------------------------------------------- 3. la complétude
  if new.status = 'published' then
    v_reason := public.content_publish_blocker(v_entity, to_jsonb(new));
    if v_reason is not null then
      raise exception 'Publication impossible : %.', v_reason using errcode = 'OL031';
    end if;
  end if;

  return new;
end;
$fn$;

comment on function public.content_status_guard is
  'Garde des changements de statut du contenu : transition légale, rôle autorisé, élément complet.';

revoke execute on function public.content_status_guard() from public, anon, authenticated;

create trigger texts_content_status_guard
  before insert or update on public.texts
  for each row execute function public.content_status_guard();

create trigger exercises_content_status_guard
  before insert or update on public.exercises
  for each row execute function public.content_status_guard();

create trigger themes_content_status_guard
  before insert or update on public.themes
  for each row execute function public.content_status_guard();

create trigger badges_content_status_guard
  before insert or update on public.badges
  for each row execute function public.content_status_guard();

-- ========================================== restaurer une révision
-- L'historique existait sans moyen de s'en servir. Le voir sans pouvoir y
-- revenir ne sauve rien : ce qu'on veut, un lundi matin, c'est annuler la
-- modification de vendredi.
--
-- DEUX CHOIX EXPLICITES :
--   - le STATUT n'est jamais restauré. Revenir au contenu de la semaine
--     dernière ne doit pas republier en silence un élément retiré depuis.
--   - rien n'est supprimé. La restauration est une modification comme une
--     autre, donc le trigger d'historique garde une photo de l'état d'avant.
--     On peut défaire une restauration.
create or replace function public.restore_content_revision(
  p_entity_type text,
  p_entity_id uuid,
  p_revision integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_snapshot jsonb;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Seule l''équipe éditoriale restaure une révision.'
      using errcode = 'OL033';
  end if;

  select r.snapshot
    into v_snapshot
    from public.content_revisions as r
   where r.entity_type = p_entity_type
     and r.entity_id = p_entity_id
     and r.revision = p_revision;

  if v_snapshot is null then
    raise exception 'Révision introuvable.' using errcode = 'OL034';
  end if;

  if p_entity_type = 'text' then
    update public.texts set
      slug         = v_snapshot ->> 'slug',
      subject_code = v_snapshot ->> 'subject_code',
      level_code   = v_snapshot ->> 'level_code',
      theme_slug   = v_snapshot ->> 'theme_slug',
      title        = v_snapshot -> 'title',
      body         = v_snapshot -> 'body'
     where id = p_entity_id;

  elsif p_entity_type = 'exercise' then
    update public.exercises set
      type              = (v_snapshot ->> 'type')::public.exercise_type,
      subject_code      = v_snapshot ->> 'subject_code',
      level_code        = v_snapshot ->> 'level_code',
      text_id           = nullif(v_snapshot ->> 'text_id', '')::uuid,
      content           = v_snapshot -> 'content',
      correct_choice_id = v_snapshot ->> 'correct_choice_id',
      schema_version    = (v_snapshot ->> 'schema_version')::integer
     where id = p_entity_id;

  else
    raise exception 'Type d''élément non restaurable : %.', p_entity_type
      using errcode = 'OL035';
  end if;

  if not found then
    raise exception 'Élément introuvable.' using errcode = 'OL034';
  end if;

  return jsonb_build_object(
    'entity_type', p_entity_type,
    'entity_id', p_entity_id,
    'restored_revision', p_revision
  );
end;
$fn$;

comment on function public.restore_content_revision is
  'Réécrit un élément depuis une révision. Ne touche pas au statut, et laisse une révision derrière elle.';

revoke execute on function public.restore_content_revision(text, uuid, integer) from public, anon;
grant execute on function public.restore_content_revision(text, uuid, integer) to authenticated;

-- ========================================== purge des révisions
-- Sans purge, l'historique d'un exercice corrigé chaque semaine pendant cinq
-- ans compte deux cent cinquante lignes dont personne ne lira les deux cents
-- premières.
create or replace function public.purge_content_revisions()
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
           row_number() over (
             partition by r.entity_type, r.entity_id
             order by r.revision desc
           ) as rang
      from public.content_revisions as r
  )
  delete from public.content_revisions as r
   where r.id in (select c.id from classees as c where c.rang > v_keep);

  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$fn$;

comment on function public.purge_content_revisions is
  'Supprime les révisions au-delà de content_revisions_keep. Appelée chaque nuit par pg_cron.';

revoke execute on function public.purge_content_revisions() from public, anon, authenticated;

-- Même heure décalée que les autres tâches, et même raison : à 3 h 00 pile,
-- toute l'infrastructure du monde se réveille en même temps.
select cron.schedule(
  'overlearn-purge-content-revisions',
  '32 3 * * *',
  $cron$select public.purge_content_revisions()$cron$
);
