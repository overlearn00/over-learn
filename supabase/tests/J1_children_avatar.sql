-- L'AVATAR D'UNE CARTE D'ENFANT EST DÉCIDÉ PAR LA BASE, PAS PAR UN CLIENT.
--
-- Lot J. `children_for_device()` et `child_for_device(id)` rendent désormais le
-- COUPLE que les trois clients dessinent déjà : le choix (`avatar`) et la table
-- des formes des pièces portées (`avatar_shapes`).
--
-- Ce que ces épreuves cherchent à casser :
--   * voir l'avatar de l'enfant d'UN AUTRE COMPTE, par `children_for_device`
--     comme par `child_for_device` ;
--   * dessiner une pièce QU'AÏDA A RETIRÉE — un compte à la fois famille et
--     éditeur la voit par sa RLS d'écriture, et sa carte serait la seule à
--     l'afficher ;
--   * traiter un enfant SANS AVATAR comme une erreur : c'est le cas le plus
--     fréquent au premier lancement, et la carte doit savoir l'afficher ;
--   * laisser un visiteur non connecté appeler ces deux fonctions.
--
-- Et une épreuve qui n'attaque rien, mais qui a déjà coûté un écran cassé en
-- recette : LES CLÉS RENDUES SONT COMPARÉES CARACTÈRE PAR CARACTÈRE à ce que
-- les dessinateurs attendent. `tenue-simple` est une clé de PIÈCE et
-- `outfit-classique` une clé de FORME : un test qui vérifierait l'une en
-- croyant l'autre serait vert sur un écran vide.
begin;
create extension if not exists pgtap with schema extensions;

select plan(24);

-- ------------------------------------------------------------------ fixtures
-- Insérés sans session : `children_require_onboarding` ne s'applique pas aux
-- migrations, au seed et à la clé de service, donc aucun consentement ni code
-- parental n'est exigé pour poser les fixtures.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000ba01',
   'authenticated', 'authenticated', 'avatar.famille.une@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000ba02',
   'authenticated', 'authenticated', 'avatar.famille.deux@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000ba03',
   'authenticated', 'authenticated', 'avatar.famille.et.editrice@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Le troisième compte est à la fois une FAMILLE et une ÉDITRICE : c'est la
-- situation d'Aïda. `avatar_items_write_staff` est `for all`, donc il lit les
-- pièces en brouillon — et c'est précisément pour lui que le filtre
-- `status = 'published'` est écrit dans la fonction au lieu d'être laissé à la
-- RLS.
insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000000ba03', 'editor');

-- Mia porte un avatar écrit DIRECTEMENT dans la colonne : le chemin d'écriture
-- n'est pas l'objet de l'épreuve pour elle, son rôle est d'être l'enfant d'un
-- AUTRE compte. `teint-8` n'est portée par personne d'autre ici : c'est la
-- trace qu'on cherchera dans la réponse du premier compte.
insert into public.children (id, parent_id, first_name, level_code, avatar) values
  ('00000000-0000-4000-8000-00000000bc01', '00000000-0000-4000-8000-00000000ba01',
   'Lina', 'ce2', '{}'::jsonb),
  ('00000000-0000-4000-8000-00000000bc02', '00000000-0000-4000-8000-00000000ba01',
   'Noé', 'cm1', '{}'::jsonb),
  ('00000000-0000-4000-8000-00000000bc03', '00000000-0000-4000-8000-00000000ba02',
   'Mia', '6e', '{"skin":"teint-8"}'::jsonb),
  ('00000000-0000-4000-8000-00000000bc04', '00000000-0000-4000-8000-00000000ba03',
   'Sacha', 'ce2', '{}'::jsonb);

-- ================================= le semis passe par le VRAI chemin
-- L'avatar de Lina et celui de Sacha sont posés par `set_child_avatar`, c'est-
-- à-dire par le geste de l'enfant : une pièce refusée ici ferait échouer le
-- semis, et on l'apprendrait par cette ligne plutôt que par un vert trompeur.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000ba01',
    'role', 'authenticated'
  )::text,
  true
);

select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000000bc01',
      '{"skin":"teint-4","hair":"cheveux-longs-brun","outfit":"tenue-simple",
        "accessory":"lunettes","background":"fond-cercles"}')$$,
  'Les cinq pièces de Lina passent par le chemin d''écriture réel'
);

select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000ba03',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000000bc04',
      '{"skin":"teint-4","background":"fond-cercles"}')$$,
  'Sacha porte lui aussi le fond à cercles, pendant qu''il est encore publié'
);

-- AÏDA RETIRE UNE PIÈCE QUE DES ENFANTS PORTENT DÉJÀ.
--
-- C'est le chemin par lequel l'état survient vraiment, et il n'est pas
-- théorique : la migration `20261108090400_avatar_charte_v2.sql` a elle-même
-- repassé en brouillon les formes de la design v0. `set_child_avatar` ne
-- vérifie qu'à l'ÉCRITURE ; rien n'empêche de retirer ensuite une pièce en
-- service, et il serait pire d'obliger à vider les avatars qui la portent.
--
-- Le retrait est fait PAR L'ÉDITRICE elle-même, pas en `postgres` : c'est son
-- geste, il traverse la garde de statut (`published -> draft` est permis) et
-- il laisse une ligne au journal, comme en production.
update public.avatar_items set status = 'draft' where key = 'fond-cercles';

-- LE SEMIS EST VÉRIFIÉ AVANT DE S'APPUYER DESSUS. Si une migration future
-- interdisait de retirer une pièce portée, ce fichier cesserait de prouver
-- quoi que ce soit.
select ok(
  exists (
    select 1
      from public.children as c
      join public.avatar_items as ai on ai.key = c.avatar ->> 'background'
     where c.id = '00000000-0000-4000-8000-00000000bc04'
       and ai.status = 'draft'
  ),
  'L''état est ATTEIGNABLE : un enfant porte une pièce retirée après coup'
);

-- ================================================== 1. LE PREMIER COMPTE
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000ba01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  jsonb_array_length(public.children_for_device()),
  2,
  'Le compte reçoit ses deux profils'
);

-- 1.1 — LE CHOIX, tel que l'éditeur d'avatar l'a enregistré.
select is(
  (select e -> 'avatar' ->> 'skin'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'teint-4',
  'La carte reçoit le CHOIX : la clé de pièce enregistrée'
);

-- 1.2 — LA TABLE DES FORMES, comparée caractère par caractère aux clés que les
-- dessinateurs savent lire (`avatar.tsx`, `AvatarShapes.swift`,
-- `FormesDAvatar.kt`). Une clé de pièce n'est pas une clé de forme.
select is(
  (select e -> 'avatar_shapes' ->> 'teint-4'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'skin-4',
  'teint-4 se dessine avec la forme skin-4'
);

select is(
  (select e -> 'avatar_shapes' ->> 'cheveux-longs-brun'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'hair-long-t2',
  'cheveux-longs-brun se dessine avec hair-long-t2 — la forme ET la nuance'
);

select is(
  (select e -> 'avatar_shapes' ->> 'tenue-simple'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'outfit-classique',
  'tenue-simple se dessine avec outfit-classique : les deux noms diffèrent, et c''est le piège'
);

select is(
  (select e -> 'avatar_shapes' ->> 'lunettes'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'acc-lunettes',
  'lunettes se dessine avec acc-lunettes'
);

-- 1.3 — LA PIÈCE RETIRÉE NE SORT PAS, ET L'AVATAR RESTE DESSINABLE.
select ok(
  (select e -> 'avatar_shapes' ->> 'fond-cercles'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina') is null,
  'Une pièce RETIRÉE n''a plus de forme : la catégorie reste vide, le reste se dessine'
);

select is(
  (select e -> 'avatar' ->> 'background'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Lina'),
  'fond-cercles',
  'Mais le CHOIX de l''enfant est conservé : l''éditeur le lui redemandera, la base ne décide pas à sa place'
);

-- 1.4 — UN ENFANT SANS AVATAR : UN `null` PROPRE, DES DEUX CÔTÉS DU COUPLE.
-- `jsonb_typeof` et non `->>` : on vérifie que le client reçoit bien un `null`
-- JSON, et non une clé absente — les deux ne se décodent pas pareil.
select is(
  (select jsonb_typeof(e -> 'avatar')
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Noé'),
  'null',
  'Un enfant sans avatar rend un null JSON, pas un objet vide'
);

select is(
  (select jsonb_typeof(e -> 'avatar_shapes')
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Noé'),
  'null',
  'Et sa table des formes aussi : les deux clés se lisent de la même façon'
);

select is(
  (select e ->> 'level_code'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Noé'),
  'cm1',
  'Son profil est rendu normalement : l''absence d''avatar n''est pas une erreur'
);

-- 1.5 — `child_for_device` PORTE LE MÊME CONTRAT.
select is(
  public.child_for_device('00000000-0000-4000-8000-00000000bc01') -> 'avatar_shapes' ->> 'teint-4',
  'skin-4',
  'child_for_device rend le même couple : une carte, un appel'
);

select is(
  jsonb_typeof(
    public.child_for_device('00000000-0000-4000-8000-00000000bc02') -> 'avatar'
  ),
  'null',
  'Et la même nullité pour l''enfant sans avatar'
);

-- 1.6 — L'ACCÈS INTERDIT, TENTÉ : l'avatar de l'enfant d'un autre compte.
select is(
  public.child_for_device('00000000-0000-4000-8000-00000000bc03'),
  null,
  'child_for_device rend null pour l''enfant d''une autre famille — ni profil, ni avatar'
);

select ok(
  public.children_for_device()::text not like '%teint-8%',
  'Et la pièce que SEULE Mia porte n''apparaît nulle part dans la réponse de ce compte'
);

-- ============================== 2. LE COMPTE FAMILLE ET ÉDITEUR (AÏDA)
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000ba03',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

-- Le préalable, sans lequel l'épreuve suivante ne prouverait rien : ce compte
-- LIT bien la pièce retirée, par `avatar_items_write_staff`.
select ok(
  exists (
    select 1 from public.avatar_items
     where key = 'fond-cercles' and status = 'draft'
  ),
  'Préalable : le compte éditeur voit la pièce RETIRÉE par sa RLS d''écriture'
);

select is(
  jsonb_array_length(public.children_for_device()),
  1,
  'Il ne reçoit que son propre enfant, comme n''importe quelle famille'
);

select ok(
  (select e -> 'avatar_shapes' ->> 'fond-cercles'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Sacha') is null,
  'La pièce retirée ne se dessine pas NON PLUS pour lui : le filtre est écrit dans la fonction, pas hérité de la RLS'
);

select is(
  (select e -> 'avatar_shapes' ->> 'teint-4'
     from jsonb_array_elements(public.children_for_device()) as e
    where e ->> 'first_name' = 'Sacha'),
  'skin-4',
  'Ce qui reste publié se dessine : le filtre retire une pièce, pas l''avatar'
);

-- ============================== 3. UN VISITEUR NON CONNECTÉ N'ENTRE PAS
set local role anon;

select throws_ok(
  $$select public.children_for_device()$$,
  '42501',
  null,
  'Un visiteur NON CONNECTÉ ne peut pas appeler children_for_device'
);

select throws_ok(
  $$select public.child_for_device('00000000-0000-4000-8000-00000000bc01')$$,
  '42501',
  null,
  'Ni child_for_device'
);

select * from finish();
rollback;
