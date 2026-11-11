-- LE JOURNAL VOIT ENFIN CE QUI S'ÉCRIT, ET DIT DE QUOI IL PARLE.
--
-- Deux défauts de la recette manuelle du 11 novembre 2026 (n° 9 et n° 10).
--
-- N° 9 — IL NE VOYAIT QUE LES CHANGEMENTS DE STATUT. Créer un exercice, le
-- corriger dix fois, restaurer une version d'avant-hier : rien n'en restait.
-- « Qui a réécrit cette explication ? » n'avait pas de réponse, alors que
-- « qui l'a dépubliée ? » en avait une. C'est l'écriture qui change le contenu
-- lu par les élèves, pas seulement la publication.
--
-- N° 10 — IL PARLAIT EN IDENTIFIANTS. Chaque ligne portait un `uuid` et rien
-- d'autre. Pour savoir de quel exercice il s'agissait, il fallait ouvrir un
-- autre onglet — et si l'élément avait été supprimé entre-temps, plus moyen de
-- savoir de quoi la ligne parlait. Le journal garde donc une PHOTO DU TITRE au
-- moment du geste : elle survit à la suppression, et elle ne change pas
-- rétroactivement quand le titre change.
--
-- CE QUE LE JOURNAL NE PORTE TOUJOURS PAS : aucune donnée personnelle. Le
-- titre d'un exercice n'en est pas une — c'est du contenu éditorial, écrit
-- pour être lu par des milliers d'élèves.
--
-- POURQUOI PAS UNE JOINTURE AU LIEU D'UNE PHOTO. Parce qu'une jointure ne dit
-- que le titre d'AUJOURD'HUI, et rend NULL sur ce qui a été supprimé —
-- c'est-à-dire précisément les lignes qu'on relit un jour de doute.

-- ---------------------------------------------------------- le titre, extrait
-- Une seule fonction pour les trois tables : chacune nomme son titre
-- autrement, et l'ordre ci-dessous va du plus parlant au plus technique.
--
-- UN EXERCICE N'A PAS DE TITRE. Ni titre ni identifiant d'adresse : il n'est
-- désigné que par sa consigne. Sans la quatrième ligne ci-dessous, toutes les
-- lignes de journal des exercices — le contenu le plus nombreux — seraient
-- restées muettes, ce qui est précisément le défaut qu'on répare.
--
-- La consigne est COUPÉE à quatre-vingts caractères : c'est une légende de
-- ligne, pas une lecture, et une consigne de compréhension fait parfois trois
-- phrases.
create or replace function public.content_title_snapshot(p_row jsonb)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select nullif(btrim(coalesce(
    nullif(btrim(coalesce(p_row -> 'title' ->> 'fr', '')), ''),
    -- Une question fréquente est désignée par sa question, une formule par son
    -- nom : ni l'une ni l'autre n'a de colonne `title`.
    nullif(btrim(coalesce(p_row -> 'question' ->> 'fr', '')), ''),
    nullif(btrim(coalesce(p_row -> 'name' ->> 'fr', '')), ''),
    nullif(btrim(coalesce(p_row ->> 'slug', '')), ''),
    nullif(btrim(coalesce(p_row ->> 'code', '')), ''),
    nullif(btrim(coalesce(p_row ->> 'key', '')), ''),
    nullif(left(btrim(coalesce(p_row #>> '{content,fr,prompt}', '')), 80), ''),
    ''
  )), '')
$fn$;

comment on function public.content_title_snapshot is
  'Le titre français d''une ligne de contenu, ou son identifiant d''adresse à défaut. Sert aux photos du journal : il doit survivre à la suppression de la ligne.';

-- Aucun client ne l'appelle : elle est là pour les déclencheurs. La règle du
-- projet est qu'une fonction de `public` n'est exécutable par personne tant
-- qu'on n'a pas dit le contraire, et `50_privileges.sql` la tient.
revoke execute on function public.content_title_snapshot(jsonb) from public, anon, authenticated;

-- ------------------------------------------- le changement de statut, enrichi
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
                     -- `lessons` manquait de cette liste : les leçons sont
                     -- arrivées à la phase 3d, après l'écriture du journal, et
                     -- leurs changements de statut s'inscrivaient sous
                     -- « lessons » quand tous les autres s'inscrivent au
                     -- singulier. Deux noms pour une même chose dans un
                     -- journal, c'est une ligne qu'on ne retrouve pas.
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
    jsonb_build_object(
      'from', old.status,
      'to', new.status,
      'title', public.content_title_snapshot(v_row)
    )
  );
  return null;
end;
$fn$;

revoke execute on function public.audit_content_status() from public, anon, authenticated;

-- ------------------------------------------- la création et l'enregistrement
create or replace function public.audit_content_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_entity text := case tg_table_name
                     when 'exercises' then 'exercise'
                     when 'texts'     then 'text'
                     when 'lessons'   then 'lesson'
                     else tg_table_name
                   end;
  v_row jsonb := to_jsonb(new);
begin
  perform public.record_audit(
    case when tg_op = 'INSERT' then 'content_created' else 'content_saved' end,
    v_entity,
    v_row ->> 'id',
    jsonb_build_object('title', public.content_title_snapshot(v_row))
  );
  return null;
end;
$fn$;

comment on function public.audit_content_write is
  'Inscrit au journal la création et l''enregistrement d''un contenu, avec une photo de son titre. Les changements de statut passent par audit_content_status, qui dit en plus d''où vers où.';

revoke execute on function public.audit_content_write() from public, anon, authenticated;

-- Les déclencheurs. UNE MISE À JOUR QUI CHANGE LE STATUT N'EST PAS UN
-- ENREGISTREMENT : elle est déjà tracée, et plus précisément, par l'autre
-- déclencheur. Sans cette condition, publier écrirait deux lignes dont une
-- muette.
create trigger exercises_audit_write
  after insert on public.exercises
  for each row execute function public.audit_content_write();

create trigger exercises_audit_save
  after update on public.exercises
  for each row when (old.status is not distinct from new.status)
  execute function public.audit_content_write();

create trigger texts_audit_write
  after insert on public.texts
  for each row execute function public.audit_content_write();

create trigger texts_audit_save
  after update on public.texts
  for each row when (old.status is not distinct from new.status)
  execute function public.audit_content_write();

create trigger lessons_audit_write
  after insert on public.lessons
  for each row execute function public.audit_content_write();

create trigger lessons_audit_save
  after update on public.lessons
  for each row when (old.status is not distinct from new.status)
  execute function public.audit_content_write();

-- -------------------------------------------------------- la restauration
-- Restaurer, c'est écraser le texte actuel par un texte d'avant. C'est le
-- geste le plus lourd de conséquences de l'écran d'historique, et c'était le
-- seul qui ne laissait rien.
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
  'Remet une révision en place, pour l''équipe éditoriale. Le statut n''est PAS restauré : restaurer un texte ne le republie pas. Le geste est inscrit au journal.';

revoke execute on function public.restore_content_revision(text, uuid, integer) from public, anon;
grant execute on function public.restore_content_revision(text, uuid, integer) to authenticated;
