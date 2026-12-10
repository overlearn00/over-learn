-- LES RESSOURCES DE DÉMONSTRATION ILLUSTRÉES — posées par migration, donc
-- présentes en Recette, donc à vérifier comme du contenu réel.
--
-- Lot D1. Ces trois ressources existent pour qu'un écran de lecture puisse être
-- VU avant qu'Aïda ait du contenu illustré. Elles sont publiées : une famille
-- qui ouvre la Recette les voit. Ce fichier vérifie donc deux choses de nature
-- différente :
--
--   1. QU'ELLES MARCHENT — une image publiée sort bien avec son chemin et son
--      texte de remplacement, sans quoi la capture du lot L ne prouverait rien.
--   2. QU'ELLES NE DÉBORDENT PAS — un visiteur non connecté n'atteint ni une
--      fiche d'image en brouillon ni la fonction de lecture, et le ménage de
--      démonstration les emporte toutes, fiches d'image comprises.
--
-- Le point 2 est le vrai sujet : une donnée de démonstration publiée est la
-- forme la plus discrète d'une fuite de contenu.
begin;
create extension if not exists pgtap with schema extensions;

select plan(13);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000d1f01'::uuid,
   'authenticated', 'authenticated', 'demo.illustree@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Une fiche d'image EN BROUILLON, marquée démonstration : c'est elle que le
-- visiteur anonyme va tenter de lire.
insert into public.media (id, path, mime_type, byte_size, alt, status, is_demo)
values ('00000000-0000-4000-8000-0000000d1f02'::uuid, 'demo/brouillon-d1.png', 'image/png', 1024,
        '{"fr":"Une image de démonstration restée en brouillon"}', 'draft', true);

-- Et une image RÉELLE, qui doit survivre au ménage.
insert into public.media (id, path, mime_type, byte_size, alt, status, is_demo)
values ('00000000-0000-4000-8000-0000000d1f03'::uuid, 'reel/image-d1.png', 'image/png', 2048,
        '{"fr":"Une image qui n''est pas de la démonstration"}', 'published', false);

-- ============================================ 1. la migration a bien posé
select is(
  (select count(*)::int from public.media
    where is_demo and status = 'published' and path like 'demo/%'),
  3,
  'Trois fiches d''image de démonstration sont publiées'
);

select is(
  (select count(*)::int
     from public.texts as t
     join public.media as m on m.id = t.media_id
    where t.is_demo and t.status = 'published' and t.level_code = '4e'),
  2,
  'Deux textes de démonstration publiés en Quatrième portent une image'
);

select is(
  (select count(*)::int
     from public.lessons as l
     join public.media as m on m.id = l.media_id
    where l.is_demo and l.status = 'published' and l.level_code = '4e'),
  1,
  'Une leçon de démonstration publiée en Quatrième porte une image'
);

-- LE MARQUEUR DANS LE TITRE, ET IL COMPTE AUTANT QUE LE RESTE. `is_demo` est
-- une colonne : elle ne se voit pas depuis l'application. Un parent qui ouvre
-- la Recette ne doit pas prendre ces ressources pour du contenu d'Aïda.
select is(
  (select count(*)::int from (
     select title from public.texts where is_demo and status = 'published'
      and media_id is not null
     union all
     select title from public.lessons where is_demo and status = 'published'
      and media_id is not null
   ) as r
   where r.title ->> 'fr' like 'Démo —%' and r.title ->> 'en' like 'Demo —%'),
  3,
  'Les trois ressources illustrées annoncent « Démo » dans leur titre, en français comme en anglais'
);

-- ====================================== 2. ce qu'un parent connecté obtient
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000d1f01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  public.resource_detail('text', 'demo-prix-au-kilo') ->> 'media_path',
  'demo/budget-courses.png',
  'Le texte large sort avec le chemin de son illustration'
);

select is(
  public.resource_detail('text', 'demo-lire-une-moyenne') ->> 'media_path',
  'demo/climat-moyennes.png',
  'Le texte haut sort avec le chemin de son illustration'
);

select is(
  public.resource_detail('lesson', 'demo-vingt-cinq-sur-cent') ->> 'media_path',
  'demo/pourcentages.png',
  'La leçon carrée sort avec le chemin de son illustration'
);

select ok(
  coalesce(
    btrim(public.resource_detail('lesson', 'demo-vingt-cinq-sur-cent') #>> '{media_alt,fr}'),
    ''
  ) <> '',
  'Le texte de remplacement voyage avec le chemin : sans lui, l''image n''existe pas pour un lecteur d''écran'
);

-- ============================ 3. LES ACCÈS INTERDITS, TENTÉS, PAS SUPPOSÉS
set local role anon;

select is(
  (select count(*)::int from public.media where status <> 'published'),
  0,
  'Un visiteur NON CONNECTÉ ne voit aucune fiche d''image en brouillon, même de démonstration'
);

select throws_ok(
  $$select public.resource_detail('text', 'demo-prix-au-kilo')$$,
  '42501',
  null,
  'Un visiteur NON CONNECTÉ ne peut pas lire la fiche d''une ressource de démonstration'
);

-- ===================== 4. le ménage emporte les fiches d'image, et elles seules
set local role authenticated;
-- Identifiant littéral de l'administrateur du seed, pour la même raison qu'en
-- `70_demo_content_and_parent_pin.sql` : lire `staff_members` ici se ferait
-- avec des droits qui ne voient pas la ligne cherchée.
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', 'dddddddd-0000-4000-8000-000000000004',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

select lives_ok(
  $$select public.delete_demo_content()$$,
  'Un administrateur passe le ménage de démonstration'
);

reset role;

select is(
  (select count(*)::int from public.media where is_demo),
  0,
  'Plus aucune fiche d''image de démonstration : le ménage les emporte aussi'
);

select is(
  (select count(*)::int from public.media
    where id = '00000000-0000-4000-8000-0000000d1f03'::uuid),
  1,
  'L''image qui n''est PAS de la démonstration est intacte'
);

select * from finish();
rollback;
