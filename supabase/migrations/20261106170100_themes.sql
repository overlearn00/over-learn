-- Les thèmes deviennent un référentiel.
--
-- Jusqu'ici `texts.theme` était du texte libre. Conséquence : « vie
-- quotidienne », « Vie quotidienne » et « vie-quotidienne » étaient trois
-- thèmes différents, et aucun écran ne pouvait proposer une liste fiable.
--
-- Pourquoi un référentiel ÉDITABLE et pas une énumération SQL : la liste
-- appartient à Aïda, qui n'est pas développeuse. Une `enum` lui demanderait
-- une migration pour ajouter « les volcans ». Ici, c'est un INSERT depuis
-- l'administration.
--
-- La liste semée ci-dessous est PROVISOIRE. Elle sert à faire tourner les
-- écrans de la phase 2 ; la vraie liste viendra d'Aïda et sera un UPDATE.

create table public.themes (
  slug text primary key,
  label jsonb not null,
  description jsonb,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  status public.content_status not null default 'draft',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint themes_slug_format check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint themes_label_has_fr check (public.has_fr(label)),
  constraint themes_description_has_fr check (description is null or public.has_fr(description))
);

comment on table public.themes is
  'Thèmes des textes et des exercices. Référentiel éditable par l''administration, jamais une énumération SQL.';
comment on column public.themes.slug is
  'Identifiant stable, en minuscules sans accent. Le libellé affiché vit dans label, par langue.';
comment on column public.themes.is_active is
  'Un thème retiré du catalogue reste en base : les textes déjà publiés gardent leur rattachement.';

create trigger themes_set_updated_at
  before update on public.themes
  for each row execute function public.set_updated_at();

-- ------------------------------------------------------------------ accès
alter table public.themes enable row level security;

revoke all on public.themes from public, anon, authenticated;
grant select on public.themes to anon, authenticated;
grant insert, update, delete on public.themes to authenticated;

-- Les clients ne voient que les thèmes publiés ET actifs : un thème en
-- préparation ne doit pas apparaître dans un filtre côté enfant.
create policy themes_read_published on public.themes
  for select to anon, authenticated
  using (status = 'published' and is_active);

create policy themes_write_staff on public.themes
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ------------------------------------------------------------- liste semée
-- PROVISOIRE : à remplacer par la liste d'Aïda, sans migration.
insert into public.themes (slug, label, description, sort_order, status) values
  ('vie-quotidienne',
   '{"fr":"Vie quotidienne","en":"Everyday life"}',
   '{"fr":"Courses, transports, maison, argent de poche.","en":"Shopping, transport, home, pocket money."}',
   10, 'published'),
  ('nature-et-environnement',
   '{"fr":"Nature et environnement","en":"Nature and environment"}',
   '{"fr":"Animaux, saisons, climat, déchets.","en":"Animals, seasons, climate, waste."}',
   20, 'published'),
  ('sciences-et-techniques',
   '{"fr":"Sciences et techniques","en":"Science and technology"}',
   '{"fr":"Expériences, inventions, espace, numérique.","en":"Experiments, inventions, space, digital."}',
   30, 'published'),
  ('histoire-et-societe',
   '{"fr":"Histoire et société","en":"History and society"}',
   '{"fr":"Époques, métiers, vivre ensemble.","en":"Eras, trades, living together."}',
   40, 'published'),
  ('arts-et-culture',
   '{"fr":"Arts et culture","en":"Arts and culture"}',
   '{"fr":"Musique, dessin, théâtre, musées.","en":"Music, drawing, theatre, museums."}',
   50, 'published'),
  ('sport-et-corps',
   '{"fr":"Sport et corps","en":"Sport and body"}',
   '{"fr":"Jeux, entraînement, sommeil, alimentation.","en":"Games, training, sleep, food."}',
   60, 'published'),
  ('voyages-et-ailleurs',
   '{"fr":"Voyages et ailleurs","en":"Travel and elsewhere"}',
   '{"fr":"Pays, langues, cartes, récits de voyage.","en":"Countries, languages, maps, travel stories."}',
   70, 'published'),
  ('pop-culture',
   '{"fr":"Pop culture","en":"Pop culture"}',
   '{"fr":"Jeux vidéo, séries, bandes dessinées, musique actuelle.","en":"Video games, series, comics, current music."}',
   80, 'published');

-- -------------------------------------------- rattachement des textes
-- Un texte porte UN thème. Plusieurs thèmes auraient demandé une table de
-- liaison, donc un écran de sélection multiple, donc un choix éditorial que
-- personne n'a encore fait. On commencera simple : ajouter la table plus tard
-- coûte une migration, retirer un choix qu'on a pris en coûte deux.

alter table public.texts
  add column theme_slug text references public.themes (slug) on update cascade;

update public.texts
   set theme_slug = case btrim(lower(theme))
     when 'vie quotidienne' then 'vie-quotidienne'
     when 'pop culture'     then 'pop-culture'
   end;

-- Garde-fou : si un texte reste sans thème, la migration échoue ici plutôt
-- que de laisser passer une donnée muette.
do $$
declare
  v_orphans text;
begin
  select string_agg(distinct theme, ', ')
    into v_orphans
    from public.texts
   where theme_slug is null;

  if v_orphans is not null then
    raise exception 'Thèmes sans correspondance dans le référentiel : %. Ajouter la ligne dans public.themes, puis rejouer.', v_orphans;
  end if;
end;
$$;

alter table public.texts
  alter column theme_slug set not null;

alter table public.texts
  drop column theme;

comment on column public.texts.theme_slug is
  'Thème du texte, pris dans le référentiel public.themes.';

create index texts_theme_slug_idx on public.texts (theme_slug);
