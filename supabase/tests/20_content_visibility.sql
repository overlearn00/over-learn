-- Visibilité du contenu : les clients ne lisent que `published`.
begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f1', 'authenticated', 'authenticated', 'test.parent@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f2', 'authenticated', 'authenticated', 'test.editor2@overlearn.test', '', now(), now());

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000f2', 'editor');

-- Matière propre au test : le seed a déjà inséré du contenu de démo, donc
-- compter toutes les lignes mesurerait le seed, pas ce que le test vérifie.
insert into public.subjects (code, label, is_active)
values ('matiere-test', '{"fr":"Matière de test"}', false);

insert into public.exercises (type, subject_code, level_code, prompt, choices, correct_choice_id, explanation, status)
values
  ('reformulation', 'matiere-test', '4e',
   '{"fr":"Publié"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'published'),
  ('reformulation', 'matiere-test', '4e',
   '{"fr":"Brouillon"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'draft'),
  ('reformulation', 'matiere-test', '4e',
   '{"fr":"En relecture"}', '[{"id":"a"},{"id":"b"}]', 'a', '{"fr":"Explication"}', 'review');

-- --- Visiteur anonyme ------------------------------------------------------
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select is(
  (select count(*)::int from public.exercises where subject_code = 'matiere-test'),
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
  (select count(*)::int from public.exercises where subject_code = 'matiere-test'),
  1,
  'Un parent connecté ne voit que les exercices publiés'
);

-- Une tentative d'écriture sur une ligne invisible ne lève pas d'erreur : la RLS
-- la rend simplement sans effet. C'est donc l'ABSENCE d'effet qu'on vérifie,
-- sinon le test passerait pour de mauvaises raisons.
select lives_ok(
  $$update public.exercises set status = 'published' where status = 'draft'$$,
  'La tentative de publication par un parent ne provoque pas d''erreur'
);

-- Vérification faite en tant que postgres : en restant le parent, on compterait
-- ce que la RLS lui montre (rien), et le test passerait sans rien prouver.
reset role;

select is(
  (select count(*)::int from public.exercises
    where subject_code = 'matiere-test' and status = 'draft'),
  1,
  'Mais le brouillon est toujours un brouillon : la tentative n''a touché aucune ligne'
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
  (select count(*)::int from public.exercises where subject_code = 'matiere-test'),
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
