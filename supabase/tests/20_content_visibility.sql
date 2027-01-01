-- Visibilité du contenu : les clients ne lisent que `published`.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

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

insert into public.exercises
  (type, subject_code, level_code, content, correct_choice_id, status, publish_at)
values
  ('reformulation', 'matiere-test', '4e',
   '{"fr":{"prompt":"Publié","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
   'a', 'published', null),
  ('reformulation', 'matiere-test', '4e',
   '{"fr":{"prompt":"Brouillon","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
   'a', 'draft', null),
  ('reformulation', 'matiere-test', '4e',
   '{"fr":{"prompt":"En relecture","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
   'a', 'review', null),
  -- Publié mais daté dans le futur : invisible jusqu'à sa date.
  ('reformulation', 'matiere-test', '4e',
   '{"fr":{"prompt":"Programmé","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
   'a', 'published', now() + interval '30 days'),
  -- Archivé : retiré de la circulation sans être supprimé.
  ('reformulation', 'matiere-test', '4e',
   '{"fr":{"prompt":"Archivé","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
   'a', 'archived', null);

-- --- Visiteur anonyme ------------------------------------------------------
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select throws_ok(
  $$select count(*) from public.exercises where subject_code = 'matiere-test'$$,
  '42501',
  null,
  'Un visiteur sans compte ne lit aucun exercice, même publié (ADR 0096)'
);

-- --- Parent connecté -------------------------------------------------------
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f1', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.exercises where status <> 'published'),
  0,
  'Aucun brouillon ni contenu en relecture ne fuit vers un parent'
);

-- La publication programmée est une porte temporelle, pas un statut : un
-- contenu publié mais daté demain ne doit pas sortir aujourd'hui.
select is(
  (select count(*)::int from public.exercises
    where subject_code = 'matiere-test' and publish_at is not null),
  0,
  'Un contenu à publication différée reste invisible avant sa date'
);

select is(
  (select count(*)::int from public.exercises
    where subject_code = 'matiere-test' and status = 'archived'),
  0,
  'Un contenu archivé n''est plus visible'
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
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f2', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.exercises where subject_code = 'matiere-test'),
  5,
  'Un éditeur voit brouillon, relecture, programmé et archivé'
);

-- Le français reste obligatoire : c'est désormais le schéma JSON qui le dit.
select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id, status)
    values ('reformulation', 'matiere-test', '4e',
            '{"en":{"prompt":"English only","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
            'a', 'draft')$$,
  '23514',
  null,
  'Un contenu sans version française est refusé par le schéma JSON'
);

select * from finish();
rollback;
