-- Suppression du contenu de démonstration, et code d'accès à l'espace parent.
begin;
create extension if not exists pgtap with schema extensions;

select plan(15);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f8',
   'authenticated', 'authenticated', 'parent.pin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000f9',
   'authenticated', 'authenticated', 'editeur.demo@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000f9', 'editor');

-- Un contenu qui n'est PAS de démonstration : il doit survivre.
insert into public.subjects (code, label, is_active)
values ('matiere-reelle', '{"fr":"Matière réelle"}', false);

insert into public.exercises
  (type, subject_code, level_code, content, correct_choice_id, status, is_demo)
values ('reformulation', 'matiere-reelle', '4e',
        '{"fr":{"prompt":"Vrai contenu","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
        'a', 'published', false);

-- --- Qui peut effacer le contenu de démonstration --------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f8', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.delete_demo_content()$$,
  '42501', null,
  'Un parent ne peut pas supprimer le contenu de démonstration'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f9', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.delete_demo_content()$$,
  '42501', null,
  'Un éditeur non plus : la fonction est réservée aux administrateurs'
);

-- --- L'administrateur, lui, peut -------------------------------------------
reset role;

select ok(
  (select count(*) from public.exercises where is_demo) > 0,
  'Le seed a bien posé du contenu marqué comme démonstration'
);

-- Les leçons sont arrivées avec la design v1, APRÈS la fonction. Vérifier
-- qu'elles existent avant l'appel, sinon l'assertion d'après passerait pour une
-- base vide.
select ok(
  (select count(*) from public.lessons where is_demo) > 0,
  'Le seed a bien posé une leçon de démonstration'
);

set local role authenticated;
-- Identifiant littéral de l'administrateur du seed : lire staff_members ici
-- serait fait avec les droits de l'éditeur, qui ne voit que sa propre ligne —
-- la sous-requête rendrait NULL et le test échouerait pour la mauvaise raison.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', 'dddddddd-0000-4000-8000-000000000004', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  (public.delete_demo_content() ->> 'exercises')::int > 0,
  'Un administrateur supprime le contenu de démonstration et reçoit le compte'
);

reset role;

select is(
  (select count(*)::int from public.exercises where is_demo),
  0,
  'Plus aucun exercice de démonstration'
);

select is(
  (select count(*)::int from public.texts where is_demo),
  0,
  'Plus aucun texte de démonstration'
);

select is(
  (select count(*)::int from public.lessons where is_demo),
  0,
  'Plus aucune leçon de démonstration : la fonction les emporte aussi'
);

select is(
  (select count(*)::int from public.badges where is_demo),
  0,
  'Plus aucun badge de démonstration'
);

select is(
  (select count(*)::int from public.exercises where subject_code = 'matiere-reelle'),
  1,
  'Le contenu réel, lui, est intact'
);

-- --- Code d'accès à l'espace parent ---------------------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000f8', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  public.verify_parent_pin('0000'),
  'ok',
  'Sans code défini, l''espace parent n''est pas verrouillé'
);

select throws_ok(
  $$select public.set_parent_pin('abc')$$,
  '23514', null,
  'Un code non numérique est refusé'
);

select lives_ok(
  $$select public.set_parent_pin('4721')$$,
  'Un code à quatre chiffres est accepté'
);

select ok(
  public.verify_parent_pin('4721') = 'ok' and public.verify_parent_pin('1234') = 'wrong',
  'Le bon code est reconnu, un autre est rejeté'
);

-- Le code n'est jamais stocké en clair, et le parent ne peut pas écrire le
-- haché lui-même : seul set_parent_pin le fait.
reset role;

select ok(
  (select pin_hash from public.parents where id = '00000000-0000-4000-8000-0000000000f8')
    not like '%4721%',
  'Le code est haché, jamais stocké en clair'
);

select * from finish();
rollback;
