-- Visibilité du contenu : les clients ne lisent que `published`.
begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f1', 'authenticated', 'authenticated', 'test.parent@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f2', 'authenticated', 'authenticated', 'test.editor2@overlearn.test', '', now(), now());

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000f2', 'editor');

insert into public.exercises (type, subject_code, level_code, prompt, choices, correct_choice_id, explanation, status)
values
  ('reformulation', 'francais', '4e',
   '{"fr":"Publié"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'published'),
  ('reformulation', 'francais', '4e',
   '{"fr":"Brouillon"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'draft'),
  ('reformulation', 'francais', '4e',
   '{"fr":"En relecture"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'review');

-- --- Visiteur anonyme ------------------------------------------------------
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select is(
  (select count(*)::int from public.exercises),
  1,
  'Un visiteur anonyme ne voit que les exercices publiés'
);

select is(
  (select count(*)::int from public.exercises where status <> 'published'),
  0,
  'Aucun brouillon ni contenu en relecture ne fuit vers un visiteur'
);

-- --- Parent connecté -------------------------------------------------------
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f1', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.exercises),
  1,
  'Un parent connecté ne voit que les exercices publiés'
);

select throws_ok(
  $$update public.exercises set status = 'published' where status = 'draft'$$,
  '42501',
  null,
  'Un parent ne peut pas publier du contenu'
);

-- --- Éditeur ---------------------------------------------------------------
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f2', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.exercises),
  3,
  'Un éditeur voit les brouillons et les contenus en relecture'
);

-- Le français est obligatoire sur tout champ traduisible.
select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, prompt, choices, correct_choice_id, explanation, status)
    values ('reformulation', 'francais', '4e', '{"en":"English only"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'draft')$$,
  '23514',
  null,
  'Un champ traduisible sans version française est refusé'
);

select * from finish();
rollback;
