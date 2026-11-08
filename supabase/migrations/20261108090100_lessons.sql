-- LES LEÇONS (design v1).
--
-- Les maquettes d'Aïda ouvrent un onglet « Cours » et montrent une carte
-- « Maths · Leçon ». Le produit n'avait que des TEXTES : un texte thématique
-- sert à travailler la reformulation, il n'explique pas une notion. Il
-- manquait donc un type de contenu.
--
-- POURQUOI UNE TABLE À PART ET NON UNE COLONNE SUR `texts` :
--
--   1. la forme n'est pas la même. Un texte est un corps de texte par langue ;
--      une leçon est une suite de sections titrées, validée par un schéma JSON
--      versionné — exactement comme un exercice ;
--   2. les règles de publication ne sont pas les mêmes (une leçon n'a pas de
--      thème d'intérêt obligatoire, un texte oui) ;
--   3. une colonne « type » sur `texts` aurait rendu la moitié des colonnes
--      facultatives, et une colonne facultative est une colonne qu'on finit
--      par oublier de remplir.
--
-- Ce que les deux partagent — la matière, le niveau, le statut, l'historique,
-- la RLS, le flux de publication, l'import — passe par les MÊMES fonctions. Une
-- leçon est une ressource de lecture comme un texte, et l'écran de lecture est
-- le même : c'est ce que dit la notion de « ressource » introduite par la
-- migration suivante.

create table public.lessons (
  id uuid primary key default extensions.gen_random_uuid(),
  slug text not null unique,
  subject_code text not null references public.subjects (code) on update cascade,
  level_code text not null references public.school_levels (code) on update cascade,
  title jsonb not null,
  -- Sections titrées, par langue. Forme validée par `content_schema('lesson', 1)`.
  content jsonb not null,
  schema_version integer not null default 1,
  -- Illustration facultative, comme pour un texte.
  media_id uuid references public.media (id) on delete set null,
  status public.content_status not null default 'draft',
  -- Marque le contenu de démonstration, pour pouvoir le retirer d'un bloc.
  is_demo boolean not null default false,
  -- Publication programmée. NULL = visible dès que le statut est `published`.
  publish_at timestamptz,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint lessons_slug_format check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint lessons_title_has_fr check (public.has_fr(title)),
  constraint lessons_content_has_fr check (public.has_fr(content)),
  constraint lessons_schema_version_known check (schema_version = 1),
  constraint lessons_content_matches_schema
    check (extensions.jsonb_matches_schema(
      public.content_schema('lesson', 1)::json,
      content
    ))
);

comment on table public.lessons is
  'Leçons : une notion expliquée, en sections titrées. Lues dans l''onglet « Cours ».';
comment on column public.lessons.content is
  'Sections par langue, validées par content_schema(''lesson'', 1). Une section = une page à l''écran.';

create index lessons_lookup_idx on public.lessons (status, subject_code, level_code);

create trigger lessons_set_updated_at
  before update on public.lessons
  for each row execute function public.set_updated_at();

-- ============================================ historique
-- La table d'historique n'acceptait que deux types d'élément : sa contrainte
-- doit s'ouvrir AVANT que le trigger n'écrive, sinon la première modification
-- d'une leçon échouerait.
alter table public.content_revisions
  drop constraint content_revisions_entity_type_known;

alter table public.content_revisions
  add constraint content_revisions_entity_type_known
  check (entity_type in ('exercise', 'text', 'lesson'));

-- La fonction d'historique doit nommer la nouvelle table au SINGULIER : sans
-- cela, l'historique d'une leçon serait rangé sous « lessons », que la
-- contrainte ci-dessus refuse et que la restauration ne saurait pas lire.
create or replace function public.record_content_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_entity_type text;
  v_next integer;
begin
  v_entity_type := case tg_table_name
                     when 'exercises' then 'exercise'
                     when 'texts' then 'text'
                     when 'lessons' then 'lesson'
                     else tg_table_name
                   end;

  select coalesce(max(revision), 0) + 1 into v_next
    from public.content_revisions
   where entity_type = v_entity_type and entity_id = old.id;

  insert into public.content_revisions (entity_type, entity_id, revision, snapshot, changed_by)
  values (v_entity_type, old.id, v_next, to_jsonb(old), auth.uid());

  return new;
end;
$fn$;

revoke execute on function public.record_content_revision() from public, anon, authenticated;

create trigger lessons_record_revision
  after update on public.lessons
  for each row execute function public.record_content_revision();

-- Même correction pour le journal d'audit : « lessons » au pluriel désignerait
-- un type d'élément que l'écran du journal ne sait pas nommer.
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
                     when 'lessons'      then 'lesson'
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

-- ============================================================ RLS
-- Deny par défaut, comme chaque table du projet, référentiels compris.
alter table public.lessons enable row level security;

revoke all on public.lessons from public, anon, authenticated;
grant select on public.lessons to authenticated;
grant insert, update, delete on public.lessons to authenticated;

-- Les clients ne lisent que le publié, et seulement une fois la date de
-- publication passée. `publish_at` se compare à l'horloge RÉELLE et non à
-- `app_now` : une publication est GLOBALE, et un compte de test décalé ne doit
-- pas découvrir une leçon que personne d'autre ne voit (même raisonnement que
-- 20261106130400_publish_at_visibility.sql).
create policy lessons_read_published on public.lessons
  for select to authenticated
  using (status = 'published' and (publish_at is null or publish_at <= now()));

create policy lessons_write_staff on public.lessons
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ============================================ flux de publication
-- `content_publish_blocker` est redéfinie EN ENTIER : une fonction partielle
-- rendrait « publiable » tout ce qu'elle a cessé de connaître.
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

    if p_row ->> 'media_id' is not null
       and not exists (
         select 1 from public.media as m
          where m.id = (p_row ->> 'media_id')::uuid
            and m.status = 'published'
       ) then
      return 'l''image d''illustration n''est pas publiée';
    end if;

    return null;
  end if;

  -- NOUVEAU : une leçon.
  if p_entity = 'lesson' then
    if coalesce(btrim(p_row #>> '{title,fr}'), '') = '' then
      return 'titre français vide';
    end if;

    if coalesce(btrim(p_row #>> '{content,fr,summary}'), '') = '' then
      return 'résumé français vide : la bibliothèque n''aurait que le titre à montrer';
    end if;

    -- Le schéma JSON exige au moins une section ; il n'exige pas qu'elle dise
    -- quelque chose. Une leçon publiée dont la première section est vide
    -- s'ouvrirait sur une page blanche.
    if coalesce(btrim(p_row #>> '{content,fr,sections,0,body}'), '') = '' then
      return 'la première section française est vide';
    end if;

    if p_row ->> 'media_id' is not null
       and not exists (
         select 1 from public.media as m
          where m.id = (p_row ->> 'media_id')::uuid
            and m.status = 'published'
       ) then
      return 'l''image d''illustration n''est pas publiée';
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

  if p_entity = 'avatar_item' then
    if coalesce(btrim(p_row #>> '{label,fr}'), '') = '' then
      return 'libellé français vide';
    end if;

    if coalesce(btrim(p_row ->> 'shape_key'), '') = '' then
      return 'forme manquante';
    end if;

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

  if p_entity = 'media' then
    if coalesce(btrim(p_row #>> '{alt,fr}'), '') = '' then
      return 'texte de remplacement français vide : l''image n''existerait pas pour un lecteur d''écran';
    end if;
    return null;
  end if;

  return null;
end;
$fn$;

-- Reste FERMÉE aux clients, y compris identifiés : en lui passant un faux JSON,
-- un parent sondait quels thèmes sont publiés. C'est `content_publish_check`
-- qui est exposée, et elle vérifie le rôle.
revoke execute on function public.content_publish_blocker(text, jsonb)
  from public, anon, authenticated;

-- La garde de transition reconnaît la nouvelle table.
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
                     when 'lessons'      then 'lesson'
                     when 'themes'       then 'theme'
                     when 'badges'       then 'badge'
                     when 'avatar_items' then 'avatar_item'
                     when 'media'        then 'media'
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

create trigger lessons_content_status_guard
  before insert or update on public.lessons
  for each row execute function public.content_status_guard();

create trigger lessons_audit_status
  after update of status on public.lessons
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

-- Le contrôle « pourquoi ce brouillon n'est pas publiable » connaît la leçon.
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
  elsif p_entity = 'lesson' then
    select to_jsonb(l) into v_row from public.lessons as l where l.id = p_id::uuid;
  elsif p_entity = 'theme' then
    select to_jsonb(th) into v_row from public.themes as th where th.slug = p_id;
  elsif p_entity = 'badge' then
    select to_jsonb(b) into v_row from public.badges as b where b.code = p_id;
  elsif p_entity = 'avatar_item' then
    select to_jsonb(a) into v_row from public.avatar_items as a where a.key = p_id;
  elsif p_entity = 'media' then
    select to_jsonb(m) into v_row from public.media as m where m.id = p_id::uuid;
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

-- Restauration d'une révision : une leçon se restaure comme un texte.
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

  elsif p_entity_type = 'lesson' then
    update public.lessons set
      slug           = v_snapshot ->> 'slug',
      subject_code   = v_snapshot ->> 'subject_code',
      level_code     = v_snapshot ->> 'level_code',
      title          = v_snapshot -> 'title',
      content        = v_snapshot -> 'content',
      schema_version = (v_snapshot ->> 'schema_version')::integer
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

revoke execute on function public.restore_content_revision(text, uuid, integer) from public, anon;
grant execute on function public.restore_content_revision(text, uuid, integer) to authenticated;

-- ============================================ import en masse
-- Une leçon s'importe comme le reste. UNE SECTION PAR LIGNE : un tableur ne
-- sait pas porter un tableau dans une cellule, et demander à Aïda d'écrire du
-- JSON dans une colonne serait lui demander de programmer. Les lignes qui
-- partagent le même identifiant forment donc la même leçon, dans l'ordre du
-- fichier.
create or replace function public.content_import_columns(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $fn$
  select case p_kind
    when 'text' then array[
      'slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'
    ]
    when 'exercise' then array[
      'type', 'subject_code', 'level_code', 'text_slug',
      'prompt_fr', 'choice_1', 'choice_2', 'choice_3', 'choice_4',
      'correct', 'explanation_fr'
    ]
    when 'lesson' then array[
      'slug', 'subject_code', 'level_code', 'title_fr', 'summary_fr',
      'section_heading_fr', 'section_body_fr', 'section_kind'
    ]
    else null
  end
$fn$;

comment on function public.content_import_columns is
  'Colonnes attendues dans le tableau d''import. Sert aussi à construire le modèle à télécharger.';

revoke execute on function public.content_import_columns(text) from public, anon;
grant execute on function public.content_import_columns(text) to authenticated;

create or replace function public.content_import_row_errors(
  p_kind text,
  p_row jsonb,
  p_seen_slugs text[]
)
returns text[]
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_errors text[] := array[]::text[];
  v_slug text;
  v_subject text;
  v_level text;
  v_theme text;
  v_type text;
  v_text_slug text;
  v_correct integer;
  v_filled integer := 0;
  v_labels text[];
  v_index integer;
  v_kind_label text;
begin
  v_subject := btrim(coalesce(p_row ->> 'subject_code', ''));
  v_level := btrim(coalesce(p_row ->> 'level_code', ''));

  if not exists (select 1 from public.subjects as s
                  where s.code = v_subject and s.is_active) then
    v_errors := v_errors || format('la matière « %s » n''existe pas ou n''est pas active', v_subject);
  end if;

  if not exists (select 1 from public.school_levels as l
                  where l.code = v_level and l.is_active) then
    v_errors := v_errors || format('le niveau « %s » n''existe pas ou n''est pas actif', v_level);
  end if;

  if p_kind = 'text' then
    v_slug := btrim(coalesce(p_row ->> 'slug', ''));
    v_theme := btrim(coalesce(p_row ->> 'theme_slug', ''));

    if v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
      v_errors := v_errors ||
        'l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent'::text;
    elsif exists (select 1 from public.texts as t where t.slug = v_slug) then
      v_errors := v_errors || format('l''identifiant « %s » est déjà pris par un texte existant', v_slug);
    elsif v_slug = any (p_seen_slugs) then
      v_errors := v_errors || format('l''identifiant « %s » apparaît deux fois dans le fichier', v_slug);
    end if;

    if not exists (select 1 from public.themes as th where th.slug = v_theme) then
      v_errors := v_errors || format('le thème « %s » n''existe pas', v_theme);
    end if;

    if length(btrim(coalesce(p_row ->> 'title_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'body_fr', ''))) = 0 then
      v_errors := v_errors || 'le texte français est vide'::text;
    end if;

    return v_errors;
  end if;

  -- ---------------------------------------------------------------- leçon
  if p_kind = 'lesson' then
    v_slug := btrim(coalesce(p_row ->> 'slug', ''));

    if v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
      v_errors := v_errors ||
        'l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent'::text;
    elsif v_slug = any (p_seen_slugs) then
      -- Deux fois le même identifiant DANS LE FICHIER est ATTENDU pour une
      -- leçon : ce sont les sections successives de la même leçon. C'est aussi
      -- pour cela que le contrôle d'unicité ci-dessous doit laisser passer les
      -- lignes qui suivent — sinon l'import refuserait la section 2.
      null;
    elsif exists (select 1 from public.lessons as l where l.slug = v_slug) then
      v_errors := v_errors ||
        format('l''identifiant « %s » est déjà pris par une leçon existante', v_slug);
    end if;

    if length(btrim(coalesce(p_row ->> 'title_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'summary_fr', ''))) = 0 then
      v_errors := v_errors || 'le résumé français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'section_heading_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre de section français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'section_body_fr', ''))) = 0 then
      v_errors := v_errors || 'le contenu de section français est vide'::text;
    end if;

    v_kind_label := btrim(coalesce(p_row ->> 'section_kind', ''));
    if v_kind_label <> '' and v_kind_label not in ('notion', 'exemple', 'astuce') then
      v_errors := v_errors ||
        format('la nature de section « %s » est inconnue : notion, exemple ou astuce (ou vide)', v_kind_label);
    end if;

    return v_errors;
  end if;

  if p_kind = 'exercise' then
    v_type := btrim(coalesce(p_row ->> 'type', ''));
    v_text_slug := btrim(coalesce(p_row ->> 'text_slug', ''));

    if v_type not in ('reformulation', 'comprehension', 'positioning') then
      v_errors := v_errors ||
        format('le type « %s » est inconnu : reformulation, comprehension ou positioning', v_type);
    end if;

    if length(btrim(coalesce(p_row ->> 'prompt_fr', ''))) = 0 then
      v_errors := v_errors || 'la consigne française est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'explanation_fr', ''))) = 0 then
      v_errors := v_errors || 'l''explication française est vide'::text;
    end if;

    v_labels := array[
      btrim(coalesce(p_row ->> 'choice_1', '')),
      btrim(coalesce(p_row ->> 'choice_2', '')),
      btrim(coalesce(p_row ->> 'choice_3', '')),
      btrim(coalesce(p_row ->> 'choice_4', ''))
    ];

    for v_index in 1..4 loop
      if length(v_labels[v_index]) > 0 then
        v_filled := v_filled + 1;
      end if;
    end loop;

    if v_filled < 2 then
      v_errors := v_errors || 'il faut au moins deux propositions'::text;
    end if;

    begin
      v_correct := (btrim(coalesce(p_row ->> 'correct', '')))::integer;
    exception when others then
      v_correct := null;
    end;

    if v_correct is null or v_correct < 1 or v_correct > 4 then
      v_errors := v_errors || 'la colonne « correct » doit valoir 1, 2, 3 ou 4'::text;
    elsif length(v_labels[v_correct]) = 0 then
      v_errors := v_errors ||
        format('la colonne « correct » désigne la proposition %s, qui est vide', v_correct);
    end if;

    if v_type = 'comprehension' then
      if v_text_slug = '' then
        v_errors := v_errors ||
          'un exercice de compréhension doit indiquer le texte auquel il se rattache'::text;
      elsif not exists (select 1 from public.texts as t where t.slug = v_text_slug) then
        v_errors := v_errors || format('le texte « %s » n''existe pas', v_text_slug);
      end if;
    elsif v_text_slug <> '' and not exists (
      select 1 from public.texts as t where t.slug = v_text_slug
    ) then
      v_errors := v_errors || format('le texte « %s » n''existe pas', v_text_slug);
    end if;

    return v_errors;
  end if;

  return array['type d''import inconnu'::text];
end;
$fn$;

revoke execute on function public.content_import_row_errors(text, jsonb, text[])
  from public, anon, authenticated;

create or replace function public.import_content(p_kind text, p_rows jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_line integer := 0;
  v_imported integer := 0;
  v_rejected jsonb := '[]'::jsonb;
  v_seen text[] := array[]::text[];
  v_labels text[];
  v_choices jsonb;
  v_correct integer;
  v_index integer;
  v_ids text[] := array['a', 'b', 'c', 'd'];
  v_rank integer;
  v_text_id uuid;
  v_slug text;
  v_section jsonb;
  v_lessons integer := 0;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if public.content_import_columns(p_kind) is null then
    raise exception 'Type d''import inconnu : %.', p_kind using errcode = 'OL035';
  end if;

  if jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Le tableau de lignes est attendu.' using errcode = 'OL050';
  end if;

  -- PLAFOND DE LIGNES (phase 4). L'import tient dans UNE transaction, et un
  -- fichier de dix mille lignes n'est pas un import mais un incident. Le refus
  -- vient AVANT toute lecture de ligne, sinon on aurait déjà dépensé la mémoire
  -- qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
  end if;

  for v_row in select value from jsonb_array_elements(p_rows) loop
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen);

    if array_length(v_errors, 1) is not null then
      v_rejected := v_rejected || jsonb_build_object(
        'line', v_line + 1,
        'errors', to_jsonb(v_errors)
      );
      continue;
    end if;

    if p_kind = 'text' then
      v_seen := v_seen || btrim(v_row ->> 'slug');

      insert into public.texts (
        slug, subject_code, level_code, theme_slug, title, body, status, created_by
      ) values (
        btrim(v_row ->> 'slug'),
        btrim(v_row ->> 'subject_code'),
        btrim(v_row ->> 'level_code'),
        btrim(v_row ->> 'theme_slug'),
        jsonb_build_object('fr', btrim(v_row ->> 'title_fr')),
        jsonb_build_object('fr', btrim(v_row ->> 'body_fr')),
        'draft',
        auth.uid()
      );

    elsif p_kind = 'lesson' then
      v_slug := btrim(v_row ->> 'slug');

      v_section := jsonb_strip_nulls(jsonb_build_object(
        'heading', btrim(v_row ->> 'section_heading_fr'),
        'body', btrim(v_row ->> 'section_body_fr'),
        'kind', nullif(btrim(coalesce(v_row ->> 'section_kind', '')), '')
      ));

      -- Première ligne de cette leçon : on la crée. Lignes suivantes : la
      -- section s'ajoute à la FIN. `jsonb_insert` avec l'index -1 et
      -- `insert_after` à vrai ajoute après le dernier élément ; `jsonb_set`
      -- aurait REMPLACÉ ce dernier élément, et la leçon n'aurait jamais eu
      -- qu'une section.
      if v_slug = any (v_seen) then
        update public.lessons as l
           set content = jsonb_insert(
                 l.content,
                 array['fr', 'sections', '-1'],
                 v_section,
                 true
               )
         where l.slug = v_slug;
      else
        insert into public.lessons (
          slug, subject_code, level_code, title, content, status, created_by
        ) values (
          v_slug,
          btrim(v_row ->> 'subject_code'),
          btrim(v_row ->> 'level_code'),
          jsonb_build_object('fr', btrim(v_row ->> 'title_fr')),
          jsonb_build_object('fr', jsonb_build_object(
            'summary', btrim(v_row ->> 'summary_fr'),
            'sections', jsonb_build_array(v_section)
          )),
          'draft',
          auth.uid()
        );
        v_lessons := v_lessons + 1;
      end if;

      v_seen := v_seen || v_slug;

    else
      v_labels := array[
        btrim(coalesce(v_row ->> 'choice_1', '')),
        btrim(coalesce(v_row ->> 'choice_2', '')),
        btrim(coalesce(v_row ->> 'choice_3', '')),
        btrim(coalesce(v_row ->> 'choice_4', ''))
      ];

      v_correct := (btrim(v_row ->> 'correct'))::integer;
      v_choices := '[]'::jsonb;
      v_rank := 0;

      for v_index in 1..4 loop
        if length(v_labels[v_index]) > 0 then
          v_rank := v_rank + 1;
          v_choices := v_choices || jsonb_build_object(
            'id', v_ids[v_rank],
            'label', v_labels[v_index]
          );
          if v_index = v_correct then
            v_correct := v_rank;
          end if;
        end if;
      end loop;

      v_text_id := null;
      if btrim(coalesce(v_row ->> 'text_slug', '')) <> '' then
        select t.id into v_text_id
          from public.texts as t
         where t.slug = btrim(v_row ->> 'text_slug');
      end if;

      insert into public.exercises (
        type, subject_code, level_code, text_id, content, correct_choice_id,
        status, created_by
      ) values (
        (btrim(v_row ->> 'type'))::public.exercise_type,
        btrim(v_row ->> 'subject_code'),
        btrim(v_row ->> 'level_code'),
        v_text_id,
        jsonb_build_object('fr', jsonb_build_object(
          'prompt', btrim(v_row ->> 'prompt_fr'),
          'choices', v_choices,
          'explanation', btrim(v_row ->> 'explanation_fr')
        )),
        v_ids[v_correct],
        'draft',
        auth.uid()
      );
    end if;

    v_imported := v_imported + 1;
  end loop;

  perform public.record_audit(
    'content_imported',
    p_kind,
    v_imported::text,
    jsonb_build_object('imported', v_imported, 'rejected', jsonb_array_length(v_rejected))
  );

  return jsonb_build_object(
    'kind', p_kind,
    'imported', v_imported,
    'rejected', v_rejected,
    -- Pour une leçon, le nombre de LIGNES importées n'est pas le nombre de
    -- leçons créées : l'écran doit pouvoir dire les deux.
    'created', case when p_kind = 'lesson' then v_lessons else v_imported end
  );
end;
$fn$;

comment on function public.import_content is
  'Importe les lignes valides EN BROUILLON, en une seule transaction, et rend celles qui ont été refusées. Importer n''est pas publier.';

revoke execute on function public.import_content(text, jsonb) from public, anon;
grant execute on function public.import_content(text, jsonb) to authenticated;

-- Le rapport à blanc doit suivre la même règle : sans mémoriser l'identifiant,
-- il signalerait la section 2 d'une leçon comme un doublon.
create or replace function public.validate_content_import(p_kind text, p_rows jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_report jsonb := '[]'::jsonb;
  v_line integer := 0;
  v_valid integer := 0;
  v_seen text[] := array[]::text[];
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if public.content_import_columns(p_kind) is null then
    raise exception 'Type d''import inconnu : %.', p_kind using errcode = 'OL035';
  end if;

  if jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Le tableau de lignes est attendu.' using errcode = 'OL050';
  end if;

  -- PLAFOND DE LIGNES (phase 4). L'import tient dans UNE transaction, et un
  -- fichier de dix mille lignes n'est pas un import mais un incident. Le refus
  -- vient AVANT toute lecture de ligne, sinon on aurait déjà dépensé la mémoire
  -- qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
  end if;

  for v_row in select value from jsonb_array_elements(p_rows) loop
    -- La ligne 1 du fichier est l'en-tête : la première ligne de données est
    -- la 2. Le rapport doit désigner la ligne que la personne voit dans son
    -- tableur, pas un index de tableau.
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen);

    if p_kind in ('text', 'lesson') then
      v_seen := v_seen || btrim(coalesce(v_row ->> 'slug', ''));
    end if;

    if array_length(v_errors, 1) is null then
      v_valid := v_valid + 1;
    end if;

    v_report := v_report || jsonb_build_object(
      'line', v_line + 1,
      'ok', array_length(v_errors, 1) is null,
      'errors', to_jsonb(v_errors)
    );
  end loop;

  return jsonb_build_object(
    'kind', p_kind,
    'total', v_line,
    'valid', v_valid,
    'rejected', v_line - v_valid,
    'rows', v_report
  );
end;
$fn$;

comment on function public.validate_content_import is
  'Rapport ligne par ligne d''un import, SANS rien écrire. Les numéros de ligne sont ceux du tableur.';

revoke execute on function public.validate_content_import(text, jsonb) from public, anon;
grant execute on function public.validate_content_import(text, jsonb) to authenticated;

-- ============================================ contenu de démonstration
-- `delete_demo_content` connaissait trois tables. Une quatrième existe : sans
-- cette reprise, le jour de l'ouverture aux vraies familles, les leçons de
-- démonstration resteraient en ligne — et personne ne s'en apercevrait avant
-- qu'un enfant les lise.
create or replace function public.delete_demo_content()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_exercises integer;
  v_texts integer;
  v_lessons integer;
  v_badges integer;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seul un administrateur peut supprimer le contenu de démonstration.'
      using errcode = 'insufficient_privilege';
  end if;

  -- Les exercices d'abord : supprimer un texte emporterait ses exercices en
  -- cascade, et le compte rendu serait faux.
  delete from public.exercises where is_demo;
  get diagnostics v_exercises = row_count;

  delete from public.texts where is_demo;
  get diagnostics v_texts = row_count;

  delete from public.lessons where is_demo;
  get diagnostics v_lessons = row_count;

  delete from public.badges where is_demo;
  get diagnostics v_badges = row_count;

  return jsonb_build_object(
    'exercises', v_exercises,
    'texts', v_texts,
    'lessons', v_lessons,
    'badges', v_badges
  );
end;
$fn$;

comment on function public.delete_demo_content is
  'Supprime tout le contenu marqué is_demo, leçons comprises. Réservé aux administrateurs. Rend le compte par table.';

revoke execute on function public.delete_demo_content() from public, anon, authenticated;
grant execute on function public.delete_demo_content() to authenticated;
