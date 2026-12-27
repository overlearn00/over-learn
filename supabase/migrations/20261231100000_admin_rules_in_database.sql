-- DEUX RÈGLES QUI NE VIVAIENT QUE DANS LES ÉCRANS (lot W2).
--
-- Le site, l'iPhone et Android les tiennent chacun de leur côté ; l'API REST et une
-- session d'éditeur les ignoraient.

-- ================================ 1. supprimer une image, c'est l'administration
-- `media_write_staff` valait pour TOUT, suppression comprise. Elle donnait aussi à
-- l'équipe la lecture des brouillons : chaque geste a maintenant sa politique.
drop policy media_write_staff on public.media;

create policy media_read_staff on public.media
  for select to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy media_insert_staff on public.media
  for insert to authenticated
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy media_update_staff on public.media
  for update to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy media_delete_admin on public.media
  for delete to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

-- Le FICHIER suit la fiche : l'effacer du seau supprime l'image aussi sûrement.
--
-- Un éditeur garde un cas : le fichier SANS fiche. Les trois clients déposent le
-- fichier puis écrivent sa fiche, et retirent le fichier quand la fiche est refusée.
--
-- Déplacer ou remplacer un fichier (`update`) suit la même règle : c'est une
-- suppression sous un autre nom, et aucun client ne le fait.
--
-- La fiche se cherche avec les droits de l'appelant : l'équipe les lit toutes.
drop policy media_objects_write_staff on storage.objects;

create policy media_objects_read_staff on storage.objects
  for select to authenticated
  using (
    bucket_id = 'media'
    and public.is_staff(array['admin', 'editor']::public.staff_role[])
  );

create policy media_objects_insert_staff on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'media'
    and public.is_staff(array['admin', 'editor']::public.staff_role[])
  );

create policy media_objects_update_admin_or_orphan on storage.objects
  for update to authenticated
  using (
    bucket_id = 'media'
    and (
      public.is_staff(array['admin']::public.staff_role[])
      or (
        public.is_staff(array['admin', 'editor']::public.staff_role[])
        and not exists (
          select 1 from public.media as m where m.path = storage.objects.name
        )
      )
    )
  )
  with check (
    bucket_id = 'media'
    and public.is_staff(array['admin', 'editor']::public.staff_role[])
  );

create policy media_objects_delete_admin_or_orphan on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'media'
    and (
      public.is_staff(array['admin']::public.staff_role[])
      or (
        public.is_staff(array['admin', 'editor']::public.staff_role[])
        and not exists (
          select 1 from public.media as m where m.path = storage.objects.name
        )
      )
    )
  );

-- ==================== 2. l'adresse d'un texte ne change plus hors du brouillon
-- Elle entre dans l'adresse publique : la changer casse les liens déjà partagés.
-- Même règle que les trois écrans : le statut ACTUEL doit être « brouillon ».
--
-- L'import ne s'en aperçoit pas : il retrouve le texte par son adresse et ne la
-- réécrit pas. Une migration, elle, est tenue comme tout le monde.
create function public.texts_slug_is_frozen()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  raise exception 'L''adresse d''un texte sorti du brouillon ne change plus.'
    using errcode = 'OL072';
end;
$fn$;

comment on function public.texts_slug_is_frozen is
  'Refuse un changement d''adresse sur un texte qui n''est pas en brouillon, quel que soit le chemin.';

revoke execute on function public.texts_slug_is_frozen() from public, anon, authenticated;

create trigger texts_slug_frozen
  before update of slug on public.texts
  for each row when (old.slug is distinct from new.slug and old.status <> 'draft')
  execute function public.texts_slug_is_frozen();

-- Restaurer une révision réécrivait l'adresse de la photo : sur un texte publié dont
-- l'adresse avait changé en brouillon, le déclencheur refuserait TOUTE la
-- restauration. Le contenu revient, l'adresse reste. Seule la ligne `slug` des textes
-- change par rapport à `20261111140600`.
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
  v_title text;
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
      slug         = case when status = 'draft' then v_snapshot ->> 'slug' else slug end,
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

  -- Le titre vient de la PHOTO restaurée, pas de la ligne actuelle : c'est ce
  -- qu'on vient de remettre en place, et c'est ce que la personne reconnaîtra
  -- en relisant le journal.
  v_title := public.content_title_snapshot(v_snapshot);

  perform public.record_audit(
    'content_restored',
    p_entity_type,
    p_entity_id::text,
    jsonb_build_object('revision', p_revision, 'title', v_title)
  );

  return jsonb_build_object(
    'entity_type', p_entity_type,
    'entity_id', p_entity_id,
    'restored_revision', p_revision
  );
end;
$fn$;

comment on function public.restore_content_revision is
  'Remet une révision en place, pour l''équipe éditoriale. Le statut n''est PAS restauré : restaurer un texte ne le republie pas. L''adresse d''un texte sorti du brouillon reste la sienne. Le geste est inscrit au journal.';

revoke execute on function public.restore_content_revision(text, uuid, integer) from public, anon;
grant execute on function public.restore_content_revision(text, uuid, integer) to authenticated;

-- ==================================================================== les textes
insert into public.ui_strings (key, lang, value, description) values
  ('error.OL072', 'fr',
   'L''identifiant d''adresse de ce texte ne peut plus changer : il est sorti du brouillon, et des liens peuvent déjà le désigner.',
   'Refus de changer l''adresse d''un texte qui n''est plus en brouillon'),
  ('error.OL072', 'en',
   'This text''s address identifier can no longer change: it has left draft, and links may already point to it.',
   'Refusal to change the address of a text that is no longer a draft');

-- Le menu des deux applications est complet : plus aucune entrée n'est « pas encore
-- dans l'application ». La build 592 de TestFlight, antérieure à ce texte, ne le
-- montrait pas.
delete from public.ui_strings where key ~ '^admin\.nav\.notYet$';
