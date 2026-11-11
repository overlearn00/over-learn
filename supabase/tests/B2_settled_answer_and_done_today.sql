-- REVUE DE LA PHASE D : la bonne réponse révélée, et « fait aujourd'hui ».
--
-- Deux fonctions ajoutées par la PR 17, demandées à l'audit :
--
--   * `settled_exercise_answer` ouvre une fenêtre ÉTROITE sur une colonne que
--     les clients ne lisent pas. Ces tests cherchent à l'ouvrir trop tôt (un
--     essai reste), et à l'ouvrir sur la série d'une autre famille.
--
--   * `daily_exercise.done_today` dit « aujourd'hui ». Ces tests cherchent à
--     le faire mentir : une série ouverte puis fermée sans réponse, une série
--     d'hier dans le fuseau de la famille, une série posée sur l'heure réelle
--     alors que le compte de test vit trois jours plus tard.
--
-- Les séries et les tentatives sont posées DIRECTEMENT, en tant que
-- `postgres` : c'est le seul moyen d'écrire au caractère près une date de
-- début ou une combinaison d'essais. Que les clients ne puissent pas écrire
-- ces tables est prouvé ailleurs (50_privileges.sql, 92_attempts_and_themes.sql).
begin;
create extension if not exists pgtap with schema extensions;

select plan(12);

-- ------------------------------------------------------------- fixtures
-- A : famille réelle, fuseau par défaut (Europe/Paris).
-- B : autre famille, dont la série ne doit jamais s'ouvrir à A.
-- K : famille réelle à Kiritimati (UTC+14) : son « aujourd'hui » n'est pas
--     celui du serveur, ce qui rend le fuseau observable.
-- T : compte de TEST décalé de trois jours.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b2a01',
   'authenticated', 'authenticated', 'b2.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b2a02',
   'authenticated', 'authenticated', 'b2.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b2a03',
   'authenticated', 'authenticated', 'b2.parentK@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b2a04',
   'authenticated', 'authenticated', 'b2.parentT@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Le compte de test est déclaré AVANT d'avoir un enfant : le trigger de la
-- phase 4 refuse le passage sur un compte déjà vivant.
update public.parents set is_test_account = true
 where id = '00000000-0000-4000-8000-0000000b2a04';
insert into public.app_time_offsets (parent_id, offset_seconds)
values ('00000000-0000-4000-8000-0000000b2a04', 3 * 86400);

update public.parents set timezone = 'Pacific/Kiritimati'
 where id = '00000000-0000-4000-8000-0000000b2a03';

-- Ce décor a besoin de plus de profils que l'offre n'en inclut (deux). La
-- limite est un RÉGLAGE, et ces tests ne portent pas sur elle : on l'élargit
-- le temps du fichier. Le `rollback` final remet tout en place.
update public.app_settings set value = '12' where key = 'max_children_per_account';

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b2c01', '00000000-0000-4000-8000-0000000b2a01', 'Lina', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c02', '00000000-0000-4000-8000-0000000b2a02', 'Tom', 'ce2'),
  -- Trois enfants de A pour les trois états de `done_today`.
  ('00000000-0000-4000-8000-0000000b2c11', '00000000-0000-4000-8000-0000000b2a01', 'Rien', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c12', '00000000-0000-4000-8000-0000000b2a01', 'Vide', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c13', '00000000-0000-4000-8000-0000000b2a01', 'Fait', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c21', '00000000-0000-4000-8000-0000000b2a03', 'Hier', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c22', '00000000-0000-4000-8000-0000000b2a03', 'Auj', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c31', '00000000-0000-4000-8000-0000000b2a04', 'Reel', 'ce2'),
  ('00000000-0000-4000-8000-0000000b2c32', '00000000-0000-4000-8000-0000000b2a04', 'Simule', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000b2e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q1.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"},{"id":"c","label":"Encore"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000b2e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q2.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

-- Le nombre d'essais est un RÉGLAGE : on le fixe ici pour que le test ne
-- dépende pas de la valeur de migration.
update public.app_settings set value = '2' where key = 'attempts_max_tries_per_item';

-- ---------------------------------------------- séries de la bonne réponse
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2c01',
   'practice', 'francais', 'ce2', now()),
  ('00000000-0000-4000-8000-0000000b2502', '00000000-0000-4000-8000-0000000b2c02',
   'practice', 'francais', 'ce2', now());

-- Série de A : Q1 ratée UNE fois (un essai reste), Q2 réussie.
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2c01',
   '00000000-0000-4000-8000-0000000b2e01', 0, 1, false, 0, now(), now(), 'answered'),
  ('00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2c01',
   '00000000-0000-4000-8000-0000000b2e02', 0, 1, true, 0, now(), now(), 'answered'),
  -- Série de B : Q2 réussie. Réglée, donc révélable — mais pas à A.
  ('00000000-0000-4000-8000-0000000b2502', '00000000-0000-4000-8000-0000000b2c02',
   '00000000-0000-4000-8000-0000000b2e02', 0, 1, true, 0, now(), now(), 'answered');

-- --------------------------------------------- séries de « fait aujourd'hui »
-- « Vide » : série TERMINÉE aujourd'hui, mais sans aucune réponse (ouverte puis
-- fermée tout de suite, ou abandonnée).
-- « Fait » : série terminée aujourd'hui avec une réponse.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at, ended_at) values
  ('00000000-0000-4000-8000-0000000b2512', '00000000-0000-4000-8000-0000000b2c12',
   'practice', 'francais', 'ce2', now(), now() + interval '1 minute'),
  ('00000000-0000-4000-8000-0000000b2513', '00000000-0000-4000-8000-0000000b2c13',
   'practice', 'francais', 'ce2', now(), now() + interval '1 minute'),
  -- Kiritimati : une minute AVANT le minuit local, puis une minute APRÈS.
  ('00000000-0000-4000-8000-0000000b2521', '00000000-0000-4000-8000-0000000b2c21',
   'practice', 'francais', 'ce2',
   (date_trunc('day', now() at time zone 'Pacific/Kiritimati') - interval '1 minute')
     at time zone 'Pacific/Kiritimati',
   (date_trunc('day', now() at time zone 'Pacific/Kiritimati'))
     at time zone 'Pacific/Kiritimati'),
  ('00000000-0000-4000-8000-0000000b2522', '00000000-0000-4000-8000-0000000b2c22',
   'practice', 'francais', 'ce2',
   (date_trunc('day', now() at time zone 'Pacific/Kiritimati') + interval '1 minute')
     at time zone 'Pacific/Kiritimati',
   (date_trunc('day', now() at time zone 'Pacific/Kiritimati') + interval '2 minutes')
     at time zone 'Pacific/Kiritimati'),
  -- Compte de test : une série posée sur l'heure RÉELLE (trois jours avant son
  -- « aujourd'hui »), et une posée sur son heure applicative.
  ('00000000-0000-4000-8000-0000000b2531', '00000000-0000-4000-8000-0000000b2c31',
   'practice', 'francais', 'ce2', now(), now() + interval '1 minute'),
  ('00000000-0000-4000-8000-0000000b2532', '00000000-0000-4000-8000-0000000b2c32',
   'practice', 'francais', 'ce2', now() + interval '3 days', now() + interval '3 days 1 minute');

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
)
select s.id, s.child_id, '00000000-0000-4000-8000-0000000b2e01', 0, 1,
       true, 0, s.started_at, s.started_at, 'answered'
  from public.attempt_sessions as s
 where s.id in (
   '00000000-0000-4000-8000-0000000b2513',
   '00000000-0000-4000-8000-0000000b2521',
   '00000000-0000-4000-8000-0000000b2522',
   '00000000-0000-4000-8000-0000000b2531',
   '00000000-0000-4000-8000-0000000b2532'
 );

-- « Vide » a une tentative ABANDONNÉE : elle existe, mais ce n'est pas une
-- réponse, et elle ne doit pas faire passer la série pour faite.
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b2512', '00000000-0000-4000-8000-0000000b2c12',
   '00000000-0000-4000-8000-0000000b2e01', 0, 1, false, 0, now(), null, 'abandoned');

-- ======================================================================
-- 1. settled_exercise_answer — vu par la famille A
-- ======================================================================
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b2a01', 'role', 'authenticated')::text,
  true
);

select is(
  public.settled_exercise_answer(
    '00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2e01'),
  null,
  'Un essai raté, un essai restant : la base ne rend RIEN, et le second essai mesure encore quelque chose'
);

select is(
  public.settled_exercise_answer(
    '00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2e02'),
  'a',
  'Question réussie : la bonne réponse est rendue'
);

select throws_ok(
  $$select public.settled_exercise_answer(
      '00000000-0000-4000-8000-0000000b2502', '00000000-0000-4000-8000-0000000b2e02')$$,
  'OL010',
  null,
  'La série d''une autre famille ne s''ouvre pas, même sur une question réglée'
);

-- Second essai raté : les essais sont épuisés.
reset role;
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2c01',
   '00000000-0000-4000-8000-0000000b2e01', 0, 2, false, 0, now(), now(), 'answered');
set local role authenticated;

select is(
  public.settled_exercise_answer(
    '00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2e01'),
  'a',
  'Essais épuisés sans la trouver : la bonne réponse est rendue, c''est là qu''elle sert le plus'
);

select is(
  public.settled_exercise_answer(
    '00000000-0000-4000-8000-0000000b2501', '00000000-0000-4000-8000-0000000b2e01', 1),
  null,
  'Un autre item de la même question n''est pas réglé : rien ne sort'
);

-- ======================================================================
-- 2. daily_exercise.done_today
-- ======================================================================
select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c11') ->> 'done_today')::boolean,
  false,
  'Aucune série aujourd''hui : rien n''est fait'
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c12') ->> 'done_today')::boolean,
  false,
  'Série terminée SANS réponse : elle ne compte pas — annoncer un travail qui n''a pas eu lieu serait un mensonge'
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c13') ->> 'done_today')::boolean,
  true,
  'Série terminée avec une réponse : c''est fait'
);

-- Fuseau de la famille K.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b2a03', 'role', 'authenticated')::text,
  true
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c21') ->> 'done_today')::boolean,
  false,
  'Une minute avant le minuit LOCAL de la famille, c''était hier : le fuseau est celui de la famille'
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c22') ->> 'done_today')::boolean,
  true,
  'Une minute après le minuit local, c''est aujourd''hui'
);

-- Compte de test T, décalé de trois jours.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b2a04', 'role', 'authenticated')::text,
  true
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c31') ->> 'done_today')::boolean,
  false,
  'Compte de test : une série posée sur l''heure RÉELLE date de trois jours avant son aujourd''hui'
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-0000000b2c32') ->> 'done_today')::boolean,
  true,
  'Compte de test : une série posée sur son heure applicative est faite aujourd''hui — le jour vient d''app_now'
);

select * from finish();
rollback;
