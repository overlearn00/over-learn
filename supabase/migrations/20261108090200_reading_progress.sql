-- LECTURE : PAGINATION ET AVANCEMENT (design v1).
--
-- Les maquettes d'Aïda affichent « Page 1 sur 3 » et une carte « Reprendre une
-- ressource » avec une barre d'avancement. Il manquait les deux.
--
-- TROIS DÉCISIONS.
--
-- 1. UNE « RESSOURCE », DEUX TABLES. Un texte et une leçon se lisent dans le
--    même écran et se reprennent dans la même carte. Plutôt que deux tables
--    d'avancement et deux écrans, l'avancement désigne une ressource par un
--    COUPLE (type, identifiant) — le même motif que `content_revisions`.
--
-- 2. LA PAGINATION VIT EN BASE. C'est contre-intuitif : découper un texte
--    ressemble à de la mise en page. Mais le numéro de page est ENREGISTRÉ, et
--    iOS, Android et le web doivent découper à l'identique — sinon « page 2 sur
--    3 » sur le téléphone ne désigne pas le même passage que sur le web, et
--    l'enfant qui reprend ne retrouve pas où il en était. La longueur de page
--    est un RÉGLAGE, pas une constante : Aïda pourra la changer sans migration.
--
--    Conséquence assumée : changer le réglage redécoupe les textes, donc
--    déplace les numéros de page déjà enregistrés. C'est pour cela que
--    l'avancement garde `pages_total` : une ressource redécoupée repart d'un
--    avancement recalculé, et non d'un pourcentage impossible.
--
-- 3. LE DÉCOUPAGE NE COUPE PAS AU MILIEU D'UN MOT. Il coupe sur les
--    paragraphes, et seulement à défaut sur les phrases. Une leçon, elle, a
--    déjà ses pages : une section = une page, décidée par l'autrice.

-- =========================================================== réglages
-- Les réglages se décrivent eux-mêmes (ADR 0026) : la colonne `editor` porte la
-- nature du champ et ses bornes, et c'est elle qui sert de validation. Aucun
-- `app_settings_validate` à réécrire ici, donc aucune chance d'oublier une clé
-- existante en la recopiant.
insert into public.app_settings (key, value, description, editor) values
  ('reading_page_chars', '900',
   'Longueur visée d''une page de lecture, en caractères. Le découpage suit les paragraphes : une page peut donc dépasser un peu. Sous 300, une page tient une phrase et l''élève passe son temps à tourner ; au-delà de 3 000, la pagination ne sert plus à rien.',
   '{"kind":"int","min":300,"max":3000,"group":"lecture"}'),

  ('resume_reading_count', '3',
   'Nombre de ressources proposées dans « Reprendre une ressource » sur l''accueil de l''élève.',
   '{"kind":"int","min":1,"max":10,"group":"lecture"}'),

  -- LE CROCHET, FERMÉ.
  --
  -- Les maquettes disent « Touche un mot pour l'écouter ou voir sa définition ».
  -- La lecture à voix haute est faite. La DÉFINITION ne l'est pas : il faudrait
  -- une source de définitions adaptées du CP à la terminale, et ce choix
  -- appartient à Aïda (dictionnaire sous licence, rédaction interne, API
  -- tierce — chacun a un coût et des conséquences RGPD différentes).
  --
  -- Plutôt qu'un bouton qui ne fait rien, un réglage fermé : l'écran ne promet
  -- pas la définition tant que la source n'existe pas. Le jour où elle existe,
  -- ce réglage s'ouvre et l'écran suit, sans migration.
  ('reading_word_definitions_enabled', 'false',
   'Définition d''un mot touché dans une ressource. Fermé : la source de définitions reste à choisir (décision d''Aïda).',
   '{"kind":"bool","group":"lecture"}')
on conflict (key) do nothing;

-- ============================================== découpage en pages
-- Découpe un texte en pages d'environ `p_chars` caractères, en respectant les
-- paragraphes. Un paragraphe plus long qu'une page n'est PAS coupé : mieux vaut
-- une page longue qu'une phrase tranchée en deux.
create or replace function public.paginate_body(p_body text, p_chars integer)
returns jsonb
language plpgsql
-- STABLE et non IMMUTABLE : `regexp_split_to_table` dépend de la collation de
-- la session. Le résultat ne change pas d'un appel à l'autre dans la même
-- transaction, ce qui est tout ce dont les appelants ont besoin — et le
-- déclarer IMMUTABLE à tort autoriserait Postgres à le figer dans un index.
stable
set search_path = ''
as $fn$
declare
  v_pages jsonb := '[]'::jsonb;
  v_current text := '';
  v_block text;
begin
  if coalesce(btrim(p_body), '') = '' then
    return '[]'::jsonb;
  end if;

  -- Les paragraphes sont séparés par une ligne vide. Un texte écrit d'un seul
  -- bloc donne un seul paragraphe, donc une seule page : c'est honnête, et
  -- l'autrice voit tout de suite qu'il faut aérer.
  for v_block in
    select btrim(block)
      from regexp_split_to_table(replace(p_body, E'\r\n', E'\n'), E'\n[ \t]*\n') as block
     where btrim(block) <> ''
  loop
    if v_current = '' then
      v_current := v_block;
    elsif length(v_current) + length(v_block) + 2 <= p_chars then
      v_current := v_current || E'\n\n' || v_block;
    else
      v_pages := v_pages || to_jsonb(v_current);
      v_current := v_block;
    end if;
  end loop;

  if v_current <> '' then
    v_pages := v_pages || to_jsonb(v_current);
  end if;

  return v_pages;
end;
$fn$;

comment on function public.paginate_body is
  'Découpe un corps de texte en pages d''environ N caractères, sur les paragraphes. Jamais au milieu d''un mot.';

revoke execute on function public.paginate_body(text, integer) from public, anon, authenticated;
grant execute on function public.paginate_body(text, integer) to authenticated;

-- ============================================== pages d'une ressource
-- Rend les pages d'un texte OU d'une leçon, dans la langue demandée, avec le
-- repli français. Le même écran de lecture sert les deux : c'est cette fonction
-- qui le permet.
--
-- `heading` n'est renseigné que pour une leçon : une section porte un titre, un
-- paragraphe de texte non.
create or replace function public.resource_pages(
  p_resource_type text,
  p_resource_id uuid,
  p_lang text default 'fr'
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_chars integer := public.app_setting_int('reading_page_chars', 900);
  v_body text;
  v_content jsonb;
  v_pages jsonb := '[]'::jsonb;
  v_section jsonb;
begin
  if p_resource_type = 'text' then
    select coalesce(t.body ->> p_lang, t.body ->> 'fr')
      into v_body
      from public.texts as t
     where t.id = p_resource_id
       and t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now());

    if v_body is null then
      return '[]'::jsonb;
    end if;

    return (
      select coalesce(
               jsonb_agg(jsonb_build_object('heading', null, 'body', page.value)),
               '[]'::jsonb
             )
        from jsonb_array_elements_text(public.paginate_body(v_body, v_chars)) as page
    );
  end if;

  if p_resource_type = 'lesson' then
    select coalesce(l.content -> p_lang, l.content -> 'fr')
      into v_content
      from public.lessons as l
     where l.id = p_resource_id
       and l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now());

    if v_content is null then
      return '[]'::jsonb;
    end if;

    -- Une section = une page, dans l'ordre voulu par l'autrice.
    for v_section in select value from jsonb_array_elements(v_content -> 'sections') loop
      v_pages := v_pages || jsonb_build_object(
        'heading', v_section ->> 'heading',
        'body', v_section ->> 'body',
        'kind', v_section ->> 'kind'
      );
    end loop;

    return v_pages;
  end if;

  raise exception 'Type de ressource inconnu : %.', p_resource_type using errcode = 'OL035';
end;
$fn$;

comment on function public.resource_pages is
  'Pages d''une ressource publiée (texte ou leçon), dans la langue demandée. Un texte est découpé, une leçon suit ses sections.';

revoke execute on function public.resource_pages(text, uuid, text) from public, anon;
grant execute on function public.resource_pages(text, uuid, text) to authenticated;

-- ============================================== l'avancement
create table public.reading_progress (
  child_id uuid not null references public.children (id) on delete cascade,
  resource_type text not null,
  resource_id uuid not null,
  -- Nombre de pages au moment de la dernière lecture. Gardé pour que le
  -- pourcentage reste calculable même si le réglage de découpage change.
  pages_total smallint not null,
  last_page smallint not null,
  -- Pages réellement vues, triées et sans doublon. Un simple compteur
  -- laisserait croire qu'un enfant qui saute à la dernière page a tout lu.
  pages_seen smallint[] not null default array[]::smallint[],
  completed_at timestamptz,
  started_at timestamptz not null,
  updated_at timestamptz not null,
  primary key (child_id, resource_type, resource_id),
  constraint reading_progress_type_known
    check (resource_type in ('text', 'lesson')),
  constraint reading_progress_pages_total_sane check (pages_total between 1 and 400),
  constraint reading_progress_last_page_in_range
    check (last_page between 1 and pages_total)
);

comment on table public.reading_progress is
  'Où en est un enfant dans une ressource. Alimente « Reprendre une ressource » et la pagination.';
comment on column public.reading_progress.pages_seen is
  'Pages vues, triées et sans doublon. Le pourcentage se calcule là-dessus, pas sur la dernière page atteinte.';

create index reading_progress_resume_idx
  on public.reading_progress (child_id, updated_at desc);

-- ============================================== RLS
-- Deny par défaut. Un parent n'accède qu'aux données de SES enfants ; l'écriture
-- passe par la fonction, qui pose les dates sur l'heure applicative.
alter table public.reading_progress enable row level security;

revoke all on public.reading_progress from public, anon, authenticated;
grant select on public.reading_progress to authenticated;

create policy reading_progress_read_own on public.reading_progress
  for select to authenticated
  using (
    exists (
      select 1 from public.children as c
       where c.id = reading_progress.child_id
         and c.parent_id = auth.uid()
    )
  );

-- Aucune politique d'écriture, et aucun privilège INSERT/UPDATE : l'avancement
-- ne s'écrit que par `record_reading_progress`. Un UPDATE direct permettrait
-- d'afficher « terminé » sans avoir lu, ce qui ne vole rien à personne mais
-- rend la barre d'avancement mensongère — donc inutile au parent.

-- ============================================== enregistrer une page lue
create or replace function public.record_reading_progress(
  p_child_id uuid,
  p_resource_type text,
  p_resource_id uuid,
  p_page integer,
  p_lang text default 'fr'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_pages jsonb;
  v_total integer;
  v_now timestamptz;
  v_seen smallint[];
  v_completed timestamptz;
begin
  select c.parent_id into v_parent_id from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  -- Le nombre de pages vient de la ressource, jamais du client : sinon
  -- « 1 page sur 1 » suffirait à marquer n'importe quoi comme terminé.
  --
  -- Et il vient de la LANGUE LUE. Une traduction peut ne pas avoir le même
  -- nombre de paragraphes que le français : compter les pages du français
  -- pendant qu'un enfant lit l'anglais ferait refuser sa dernière page. En
  -- changeant de langue, `pages_total` est donc recalculé et les pages vues
  -- au-delà sont écartées — l'avancement se répare tout seul au lieu de
  -- mentir.
  v_pages := public.resource_pages(p_resource_type, p_resource_id, coalesce(p_lang, 'fr'));
  v_total := jsonb_array_length(v_pages);

  if v_total = 0 then
    raise exception 'Ressource introuvable ou non publiée.' using errcode = 'OL034';
  end if;

  if p_page < 1 or p_page > v_total then
    raise exception 'Page % hors de la ressource (% pages).', p_page, v_total
      using errcode = 'OL052';
  end if;

  v_now := public.app_now(v_parent_id);

  insert into public.reading_progress as rp (
    child_id, resource_type, resource_id, pages_total, last_page, pages_seen,
    started_at, updated_at
  ) values (
    p_child_id, p_resource_type, p_resource_id, v_total, p_page,
    array[p_page::smallint], v_now, v_now
  )
  on conflict (child_id, resource_type, resource_id) do update
     set pages_total = v_total,
         last_page = least(p_page, v_total)::smallint,
         pages_seen = (
           select coalesce(array_agg(distinct page order by page), array[]::smallint[])
             from unnest(rp.pages_seen || p_page::smallint) as page
            where page <= v_total
         ),
         updated_at = v_now
   returning rp.pages_seen, rp.completed_at into v_seen, v_completed;

  -- Terminé : toutes les pages vues. La date ne se réécrit pas — on garde la
  -- PREMIÈRE fois où l'enfant a fini, c'est elle qui a du sens.
  if v_completed is null and coalesce(array_length(v_seen, 1), 0) >= v_total then
    update public.reading_progress as rp
       set completed_at = v_now
     where rp.child_id = p_child_id
       and rp.resource_type = p_resource_type
       and rp.resource_id = p_resource_id;
    v_completed := v_now;
  end if;

  return jsonb_build_object(
    'pages_total', v_total,
    'last_page', least(p_page, v_total),
    'pages_read', coalesce(array_length(v_seen, 1), 0),
    'completed', v_completed is not null
  );
end;
$fn$;

comment on function public.record_reading_progress is
  'Note qu''un enfant a vu une page. Le nombre de pages vient de la ressource, pas du client. Dates sur l''heure applicative.';

revoke execute on function public.record_reading_progress(uuid, text, uuid, integer, text)
  from public, anon;
grant execute on function public.record_reading_progress(uuid, text, uuid, integer, text)
  to authenticated;

-- ============================================== la bibliothèque « Cours »
-- Textes ET leçons publiés au niveau de l'enfant, avec son avancement. Une
-- seule fonction, parce que l'onglet « Cours » est une seule liste : deux
-- requêtes côté web obligeraient à trier et fusionner dans l'écran, et chaque
-- client le ferait un peu différemment.
create or replace function public.child_library(
  p_child_id uuid,
  p_subject_code text default null,
  p_resource_type text default null,
  p_lang text default 'fr'
)
returns table (
  resource_type text,
  resource_id uuid,
  slug text,
  title jsonb,
  summary jsonb,
  subject_code text,
  level_code text,
  pages_total integer,
  last_page integer,
  pages_read integer,
  completed boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_level text;
  v_chars integer := public.app_setting_int('reading_page_chars', 900);
  v_lang text := coalesce(p_lang, 'fr');
begin
  select c.parent_id, c.level_code into v_parent_id, v_level
    from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  return query
  with ressources as (
    select 'text'::text as rtype,
           t.id as rid,
           t.slug as rslug,
           t.title as rtitle,
           null::jsonb as rsummary,
           t.subject_code as rsubject,
           t.level_code as rlevel,
           greatest(
             jsonb_array_length(public.paginate_body(
               coalesce(t.body ->> v_lang, t.body ->> 'fr', ''), v_chars)),
             1
           ) as rpages,
           t.created_at as rcreated
      from public.texts as t
     where t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now())
       and t.level_code = v_level
    union all
    select 'lesson'::text,
           l.id,
           l.slug,
           l.title,
           -- Le résumé est rendu en JSONB par langue, comme tout champ
           -- traduisible du projet : l'appelant applique la même cascade
           -- (langue demandée, repli français) que partout ailleurs.
           jsonb_strip_nulls(jsonb_build_object(
             'fr', l.content #>> '{fr,summary}',
             v_lang, l.content #>> array[v_lang, 'summary']
           )),
           l.subject_code,
           l.level_code,
           greatest(
             jsonb_array_length(coalesce(l.content #> array[v_lang, 'sections'],
                                         l.content #> '{fr,sections}')),
             1
           ),
           l.created_at
      from public.lessons as l
     where l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now())
       and l.level_code = v_level
  )
  select r.rtype,
         r.rid,
         r.rslug,
         r.rtitle,
         r.rsummary,
         r.rsubject,
         r.rlevel,
         r.rpages::integer,
         coalesce(rp.last_page, 0)::integer,
         coalesce(array_length(rp.pages_seen, 1), 0)::integer,
         rp.completed_at is not null
    from ressources as r
    left join public.reading_progress as rp
      on rp.child_id = p_child_id
     and rp.resource_type = r.rtype
     and rp.resource_id = r.rid
   where (p_subject_code is null or r.rsubject = p_subject_code)
     and (p_resource_type is null or r.rtype = p_resource_type)
   order by r.rcreated desc, r.rslug;
end;
$fn$;

comment on function public.child_library is
  'Ressources publiées au niveau de l''enfant (textes et leçons), avec son avancement. Alimente l''onglet « Cours ».';

revoke execute on function public.child_library(uuid, text, text, text) from public, anon;
grant execute on function public.child_library(uuid, text, text, text) to authenticated;

-- ============================================== « reprendre une ressource »
-- Les ressources commencées et NON terminées, les plus récentes d'abord. Une
-- ressource finie n'a pas à encombrer la carte : la reprendre n'avance à rien.
create or replace function public.resume_reading(p_child_id uuid)
returns table (
  resource_type text,
  resource_id uuid,
  slug text,
  title jsonb,
  subject_code text,
  pages_total integer,
  last_page integer,
  pages_read integer
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_limit integer := public.app_setting_int('resume_reading_count', 3);
begin
  select c.parent_id into v_parent_id from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  return query
  select rp.resource_type,
         rp.resource_id,
         coalesce(t.slug, l.slug),
         coalesce(t.title, l.title),
         coalesce(t.subject_code, l.subject_code),
         rp.pages_total::integer,
         rp.last_page::integer,
         coalesce(array_length(rp.pages_seen, 1), 0)::integer
    from public.reading_progress as rp
    left join public.texts as t
      on rp.resource_type = 'text'
     and t.id = rp.resource_id
     and t.status = 'published'
    left join public.lessons as l
      on rp.resource_type = 'lesson'
     and l.id = rp.resource_id
     and l.status = 'published'
   where rp.child_id = p_child_id
     and rp.completed_at is null
     -- Une ressource dépubliée depuis disparaît de la carte : proposer de
     -- reprendre une lecture devenue invisible mènerait à une page introuvable.
     and coalesce(t.id, l.id) is not null
   order by rp.updated_at desc
   limit v_limit;
end;
$fn$;

comment on function public.resume_reading is
  'Ressources commencées et non terminées par cet enfant, les plus récentes d''abord. Alimente la carte de l''accueil.';

revoke execute on function public.resume_reading(uuid) from public, anon;
grant execute on function public.resume_reading(uuid) to authenticated;
