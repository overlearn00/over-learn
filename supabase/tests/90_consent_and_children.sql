-- Phase 1 : porte de consentement, limite d'enfants, textes juridiques.
--
-- Chaque règle est testée en TENTANT de la contourner, parce qu'une règle
-- écrite dans un formulaire ne protège que le navigateur : l'API REST de
-- Supabase, elle, est publique.
begin;
create extension if not exists pgtap with schema extensions;

select plan(28);

-- Fixtures : un parent sans consentement et sans code, et un éditeur.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c0001',
   'authenticated', 'authenticated', 'phase1.neuf@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c0002',
   'authenticated', 'authenticated', 'phase1.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000c0002', 'editor');

-- Le parent neuf est un COMPTE DE TEST décalé de deux jours : c'est ce qui
-- permet de vérifier, plus bas, que la date de consentement ne suit PAS
-- l'heure simulée. Une date opposable ne se décale pas.
update public.parents set is_test_account = true
 where id = '00000000-0000-4000-8000-0000000c0001';

insert into public.app_time_offsets (parent_id, offset_seconds)
values ('00000000-0000-4000-8000-0000000c0001', 172800);

-- --- Les fonctions internes ne sont pas à la portée des clients -----------
select is(
  (select count(*)::int
     from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in (
        'consent_is_current', 'children_require_onboarding', 'children_limit_guard',
        'app_setting_int', 'require_fresh_login', 'children_parent_is_immutable',
        'app_settings_validate'
      )
      and (pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
           or pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE'))),
  0,
  'Les fonctions internes de la phase 1 ne sont exécutables par aucun rôle client'
);

-- --- Textes juridiques ----------------------------------------------------
select is(
  (select count(*)::int from public.legal_documents where published_at is not null),
  2,
  'Les CGU et la politique de confidentialité arrivent publiées avec les migrations'
);

-- Un brouillon, qui ne doit apparaître à personne côté client.
insert into public.legal_documents (doc_type, version, title, body, published_at)
values ('terms', 'cgu-brouillon', '{"fr":"Brouillon"}', '{"fr":"Texte non publié."}', null);

set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select is(
  (select count(*)::int from public.legal_documents),
  2,
  'Un visiteur anonyme lit les textes publiés — il en a besoin avant l''inscription'
);

select is(
  (select count(*)::int from public.legal_documents where version = 'cgu-brouillon'),
  0,
  'Un visiteur anonyme ne voit pas un texte juridique en brouillon'
);

select throws_ok(
  $$insert into public.legal_documents (doc_type, version, title, body)
    values ('terms', 'cgu-pirate', '{"fr":"x"}', '{"fr":"y"}')$$,
  '42501',
  null,
  'Un visiteur anonyme ne peut pas écrire un texte juridique'
);

-- --- Le parent neuf -------------------------------------------------------
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000c0001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$insert into public.legal_documents (doc_type, version, title, body)
    values ('privacy', 'conf-pirate', '{"fr":"x"}', '{"fr":"y"}')$$,
  '42501',
  null,
  'Un parent ne peut pas publier ses propres CGU'
);

-- La RLS ne crie pas : le privilège UPDATE existe (un admin en a besoin), mais
-- aucune politique ne désigne de ligne pour ce parent. L'écriture est donc SANS
-- EFFET plutôt qu'en erreur — c'est exactement le piège qu'il faut tester.
select lives_ok(
  $$update public.app_settings set value = '9999' where key = 'max_children_per_account'$$,
  'Un parent peut tenter de relever la limite d''enfants'
);

select is(
  (select value #>> '{}' from public.app_settings where key = 'max_children_per_account'),
  '2',
  'Mais la tentative est restée sans effet : la limite est inchangée'
);

select is(
  ((select public.account_state()) ->> 'needs_consent')::boolean,
  true,
  'Un compte neuf doit consentir'
);

select is(
  ((select public.account_state()) ->> 'needs_pin')::boolean,
  true,
  'Un compte neuf doit choisir un code parental'
);

-- DEUX, et non six : c'est le nombre que le site promet, et il n'y a plus
-- qu'un endroit où il est écrit (recette du 11 novembre 2026, n° 3).
select is(
  ((select public.account_state()) ->> 'max_children')::int,
  2,
  'La limite d''enfants annoncée à l''interface vient de app_settings'
);

-- Sans consentement, pas de profil enfant. C'est la règle centrale.
select throws_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'TropTot', '4e')$$,
  'OL003',
  null,
  'Pas de profil enfant avant le consentement parental (OL003)'
);

-- Une version obsolète est refusée : sinon la trace ne vaut rien.
select throws_ok(
  $$select public.record_consent('cgu-1900', 'confidentialite-1900')$$,
  'OL005',
  null,
  'Un consentement sur une version obsolète est refusé (OL005)'
);

select is(
  public.record_consent(
    public.current_legal_version('terms'),
    public.current_legal_version('privacy')
  ),
  'ok',
  'Le consentement sur les versions courantes est accepté'
);

select is(
  ((select public.account_state()) ->> 'needs_consent')::boolean,
  false,
  'Après acceptation, la porte de consentement est franchie'
);

select is(
  (select count(*)::int from public.consents
    where parent_id = '00000000-0000-4000-8000-0000000c0001'
      and terms_version = 'cgu-2026-01'
      and privacy_version = 'confidentialite-2026-01'),
  1,
  'La ligne de consentement porte les versions exactes acceptées'
);

-- --- La date de consentement suit l'horloge réelle ------------------------
-- Ce compte est décalé de deux jours (app_now). La date enregistrée doit
-- pourtant être celle de maintenant : c'est une date opposable, point de
-- départ de délais légaux, et elle ne se simule pas.
select cmp_ok(
  (select abs(extract(epoch from (consented_at - now())))::int
     from public.consents
    where parent_id = '00000000-0000-4000-8000-0000000c0001'),
  '<',
  60,
  'consented_at est posé sur l''horloge réelle, pas sur l''heure simulée du compte'
);

select cmp_ok(
  (select abs(extract(epoch from (public.app_now('00000000-0000-4000-8000-0000000c0001') - now())))::int),
  '>',
  86400,
  'et le compte est bien décalé : sans cela, le test précédent ne prouverait rien'
);

-- Consentement donné, mais toujours pas de code parental.
select throws_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'TropTot', '4e')$$,
  'OL006',
  null,
  'Pas de profil enfant avant le code parental (OL006)'
);

select is(
  public.set_parent_pin('8426'),
  'ok',
  'Le code parental se définit sans code actuel la première fois'
);

select lives_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'Premier', '4e')$$,
  'Consentement et code en place, le profil enfant est accepté'
);

-- --- La limite d'enfants --------------------------------------------------
-- Le compte porte déjà « Premier ». Le DEUXIÈME passe, le TROISIÈME est
-- refusé : c'est exactement la promesse du site, et c'est la base qui la tient
-- (recette du 11 novembre 2026, n° 3). Avant, elle en acceptait six.
select lives_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'Deuxieme', 'cp')$$,
  'Le deuxième profil passe'
);

select throws_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'Troisieme', 'cp')$$,
  'OL002',
  null,
  'Le troisième profil est refusé par la base (OL002)'
);

-- La limite vient d'un réglage, pas d'une constante : un admin peut la
-- relever, et cela s'applique tout de suite.
reset role;
update public.app_settings set value = '3' where key = 'max_children_per_account';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000c0001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000c0001', 'Apres', 'cp')$$,
  'La limite relevée s''applique immédiatement, sans migration'
);

-- Déplacer un enfant vers un autre compte contournerait la limite. Depuis
-- `20261129120000_set_reading_preferences.sql`, le rôle `authenticated` n'a
-- plus le privilège UPDATE sur `parent_id` : le refus arrive donc au
-- privilège, avant le trigger, et il est nu. Le trigger
-- `children_parent_is_immutable` garde toujours les rôles privilégiés avec son
-- code parlant OL007, et `C2_reading_preferences.sql` (section H bis) le
-- vérifie. Ce qui compte ici est que la limite ne se contourne pas : elle ne
-- se contourne pas.
select throws_ok(
  $$update public.children
       set parent_id = '00000000-0000-4000-8000-0000000c0002'
     where parent_id = '00000000-0000-4000-8000-0000000c0001'$$,
  '42501',
  null,
  'Un profil enfant ne change pas de compte propriétaire : le client n''a pas le privilège'
);

-- --- Un réglage invalide est refusé par la base ---------------------------
reset role;

select throws_ok(
  $$update public.app_settings set value = '0' where key = 'max_children_per_account'$$,
  '23514',
  null,
  'Une limite à zéro est refusée : elle fermerait l''application'
);

select throws_ok(
  $$insert into public.app_settings (key, value) values ('inconnu', '1')$$,
  '23514',
  null,
  'Une clé de réglage inconnue est refusée : la règle doit être écrite quelque part'
);

-- --- L'éditeur de contenu ne voit rien des familles -----------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000c0002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.consents),
  0,
  'Un éditeur de contenu ne lit aucun consentement'
);

select * from finish();
rollback;
