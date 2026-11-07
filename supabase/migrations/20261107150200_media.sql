-- MÉDIAS (phase 3d).
--
-- Reportée depuis la phase 2 (`docs/plan-tables-restantes.md`) parce qu'aucun
-- écran n'affichait d'image : l'avatar est en SVG tokenisé et les exercices
-- sont textuels. Elle arrive maintenant parce qu'un texte de lecture gagne à
-- être illustré, et que la décision ne peut plus attendre l'écran.
--
-- QUATRE CHOIX, et chacun a sa raison.
--
-- 1. LE SEAU EST PRIVÉ. Un seau public rendrait lisible par le monde entier
--    tout ce qui y est déposé, y compris une image encore en brouillon. Le
--    statut ne servirait alors à rien. Les clients lisent par URL signée,
--    produite côté serveur, et la politique de lecture ci-dessous n'ouvre que
--    les fichiers dont la fiche est `published`.
--
-- 2. LES TYPES ET LA TAILLE SONT DANS LE SEAU, PAS DANS LE CODE. Un contrôle
--    côté application se contourne en appelant l'API de stockage directement.
--    Le seau refuse lui-même autre chose qu'une image, et au-delà de deux
--    mégaoctets.
--
-- 3. L'EXIF EST RETIRÉ AVANT L'ENVOI, côté serveur. Une photo prise au
--    téléphone porte la position GPS, la date, le modèle de l'appareil, et
--    parfois le nom du propriétaire. Publier une image illustrant un texte pour
--    enfants ne doit pas publier le jardin de celui qui l'a prise. Le retrait
--    vit dans l'application parce qu'il faut lire les octets du fichier, ce que
--    Postgres n'a pas à faire.
--
-- 4. LE TEXTE DE REMPLACEMENT EST OBLIGATOIRE POUR PUBLIER. Une image sans
--    description n'existe pas pour un enfant qui utilise un lecteur d'écran, et
--    l'accessibilité est une règle non négociable du projet.

create table public.media (
  id uuid primary key default extensions.gen_random_uuid(),
  -- Chemin dans le seau. Unique : deux fiches pointant le même fichier
  -- feraient qu'en supprimer une casserait l'autre.
  path text not null unique,
  mime_type text not null,
  byte_size integer not null,
  width integer,
  height integer,
  -- Traduisible, français obligatoire comme partout.
  alt jsonb not null,
  status public.content_status not null default 'draft',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint media_alt_has_fr check (public.has_fr(alt)),
  constraint media_mime_allowed
    check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  -- Deux mégaoctets : au-delà, c'est une photo non préparée, et elle coûtera
  -- du temps de chargement à une famille en zone mal couverte.
  constraint media_size_limit check (byte_size > 0 and byte_size <= 2097152),
  constraint media_path_format check (path ~ '^[a-z0-9]+(?:[-/][a-z0-9]+)*\.(jpg|jpeg|png|webp)$')
);

create index media_status_idx on public.media (status, created_at desc);

comment on table public.media is
  'Fiches des images. Le fichier vit dans le seau de stockage « media » ; ici on garde le chemin, le texte de remplacement et le statut.';

create trigger media_set_updated_at
  before update on public.media
  for each row execute function public.set_updated_at();

alter table public.media enable row level security;

grant select on public.media to anon, authenticated;
grant insert, update, delete on public.media to authenticated;

create policy media_read_published on public.media
  for select to anon, authenticated using (status = 'published');

create policy media_write_staff on public.media
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- Une image rattachée à un texte de lecture.
alter table public.texts
  add column media_id uuid references public.media (id) on delete set null;

comment on column public.texts.media_id is
  'Image d''illustration. Facultative. Un texte ne se publie pas si son image n''est pas publiée.';

-- ===================================================== le seau de stockage
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'media',
  'media',
  false,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- L'équipe éditoriale dépose, remplace et supprime. `is_staff` exige `aal2`
-- depuis cette même phase : un mot de passe volé ne suffit pas à déposer une
-- image dans un produit pour enfants.
create policy media_objects_write_staff on storage.objects
  for all to authenticated
  using (
    bucket_id = 'media'
    and public.is_staff(array['admin', 'editor']::public.staff_role[])
  )
  with check (
    bucket_id = 'media'
    and public.is_staff(array['admin', 'editor']::public.staff_role[])
  );

-- Lecture : seulement les fichiers dont la FICHE est publiée. Un brouillon
-- déposé reste invisible, même si quelqu'un devine son chemin.
create policy media_objects_read_published on storage.objects
  for select to anon, authenticated
  using (
    bucket_id = 'media'
    and exists (
      select 1 from public.media as m
       where m.path = storage.objects.name
         and m.status = 'published'
    )
  );

-- ======================================= le flux de publication couvre media
-- Même raisonnement qu'en 3b pour les pièces d'avatar : une table qui porte un
-- `content_status` suit la garde, sinon son statut n'est qu'une colonne de
-- texte.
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

    -- NOUVEAU : une image non publiée laisserait un trou à la place de
    -- l'illustration, ou pire, une erreur de chargement.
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

  -- NOUVEAU : une image.
  if p_entity = 'media' then
    if coalesce(btrim(p_row #>> '{alt,fr}'), '') = '' then
      return 'texte de remplacement français vide : l''image n''existerait pas pour un lecteur d''écran';
    end if;
    return null;
  end if;

  return null;
end;
$fn$;

revoke execute on function public.content_publish_blocker(text, jsonb)
  from public, anon, authenticated;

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

create trigger media_content_status_guard
  before insert or update on public.media
  for each row execute function public.content_status_guard();

create trigger media_audit_status
  after update of status on public.media
  for each row when (old.status is distinct from new.status)
  execute function public.audit_content_status();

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
