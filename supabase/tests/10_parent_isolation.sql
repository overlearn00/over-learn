-- Cloisonnement des données entre familles. Les tests TENTENT l'accès interdit :
-- une politique RLS ne casse pas bruyamment, elle s'ouvre en silence.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

-- Fixtures : deux familles, un éditeur. Créées en tant que postgres, qui
-- contourne la RLS — c'est justement ce qu'on veut vérifier côté clients.
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', 'test.a@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', 'test.b@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000000e', 'authenticated', 'authenticated', 'test.editeur@overlearn.test', '', now(), now());

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-00000000000e', 'editor');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000000c1', '00000000-0000-4000-8000-00000000000a', 'EnfantA', '4e'),
  ('00000000-0000-4000-8000-0000000000c2', '00000000-0000-4000-8000-00000000000b', 'EnfantB', '3e');

-- --- La famille A ----------------------------------------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000000a', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.children),
  1,
  'Un parent voit ses propres enfants'
);

select is(
  (select count(*)::int from public.children where parent_id = '00000000-0000-4000-8000-00000000000b'),
  0,
  'Un parent ne voit PAS les enfants d''une autre famille'
);

select is(
  (select count(*)::int from public.parents),
  1,
  'Un parent ne voit que son propre compte'
);

-- Tentative d'écriture chez l'autre famille : la RLS doit la refuser.
select throws_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-00000000000b', 'Intrus', '4e')$$,
  '42501',
  null,
  'Un parent ne peut pas créer un enfant dans une autre famille'
);

-- Tentative d'escalade de privilèges.
select throws_ok(
  $$insert into public.staff_members (user_id, role)
    values ('00000000-0000-4000-8000-00000000000a', 'admin')$$,
  '42501',
  null,
  'Un parent ne peut pas s''attribuer un rôle staff'
);

-- Le drapeau de compte de test n'est pas à la portée du parent.
select throws_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-00000000000a'$$,
  '42501',
  null,
  'Un parent ne peut pas se déclarer compte de test'
);

-- --- Un visiteur anonyme ---------------------------------------------------
reset role;
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

-- Le visiteur anonyme ne se heurte même pas à la RLS : il n'a aucun privilège
-- SELECT sur children. Le refus arrive une couche plus tôt, c'est mieux.
select throws_ok(
  $$select count(*) from public.children$$,
  '42501',
  null,
  'Un visiteur anonyme n''a aucun privilège sur les profils enfants'
);

select throws_ok(
  $$select count(*) from public.parents$$,
  '42501',
  null,
  'Un visiteur anonyme n''a aucun privilège sur les comptes parents'
);

-- --- L'éditeur -------------------------------------------------------------
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000000e', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.children),
  0,
  'Un éditeur de contenu ne voit aucune donnée d''enfant'
);

select * from finish();
rollback;
