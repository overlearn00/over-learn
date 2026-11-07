-- Corrections de l'audit de la phase 2.
--
-- Chaque test reproduit le défaut tel qu'il se produisait, puis vérifie qu'il
-- ne se produit plus.
begin;
create extension if not exists pgtap with schema extensions;

select plan(10);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000005a001',
   'authenticated', 'authenticated', 'audit.paris@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000005a002',
   'authenticated', 'authenticated', 'audit.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-00000005a002', 'editor');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000005c001', '00000000-0000-4000-8000-00000005a001', 'Aya', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-00000005e001', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published');

insert into public.attempt_sessions (id, child_id, kind, started_at)
values ('00000000-0000-4000-8000-00000005f001',
        '00000000-0000-4000-8000-00000005c001', 'practice', now());

-- ======================================== la bonne réponse est cachée
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select throws_ok(
  $$select correct_choice_id from public.exercises limit 1$$,
  '42501',
  null,
  'Un visiteur anonyme ne lit pas la bonne réponse : il la lirait avant de répondre'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000005a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select correct_choice_id from public.exercises limit 1$$,
  '42501',
  null,
  'Un parent connecté non plus — et l''enfant joue dans sa session'
);

select lives_ok(
  $$select id, type, content, status from public.exercises limit 1$$,
  'Le reste de l''exercice reste lisible : seule la réponse est retirée'
);

-- La justesse continue d'être rendue par la base, qui lit la colonne pour nous.
select is(
  (select (public.record_attempt(
      '00000000-0000-4000-8000-00000005f001',
      '00000000-0000-4000-8000-00000005e001',
      'a') ->> 'is_correct')::boolean),
  true,
  'La bonne réponse est toujours reconnue : record_attempt lit la colonne, pas le client'
);

select throws_ok(
  $$select public.staff_exercise_answer('00000000-0000-4000-8000-00000005e001')$$,
  '42501',
  null,
  'Et un parent ne passe pas par la porte de l''équipe éditoriale'
);

-- L'éditeur, lui, en a besoin pour corriger un exercice.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000005a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  public.staff_exercise_answer('00000000-0000-4000-8000-00000005e001'),
  'a',
  'Un éditeur lit la réponse par la fonction prévue : l''administration de la phase 3 en dépend'
);

-- ======================================== séries de jours à Paris
-- Le défaut : les dates étaient découpées en UTC. Une réponse donnée à
-- 00 h 30 à Paris comptait pour la veille (22 h 30 UTC l'été), et une série
-- se brisait — ou se fabriquait — sans raison visible.
--
-- Trois réponses à 00 h 30 heure de Paris, trois jours de suite : en UTC ce
-- sont trois dates distinctes aussi, mais DÉCALÉES. Le test qui compte est
-- celui du couple 23 h 50 / 00 h 10, ci-dessous : deux jours à Paris, un seul
-- en UTC l'hiver.
set local role postgres;

delete from public.attempts where child_id = '00000000-0000-4000-8000-00000005c001';

-- 23 h 50 et 00 h 10, heure de Paris, à cheval sur minuit : DEUX jours.
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-00000005f001', '00000000-0000-4000-8000-00000005c001',
   '00000000-0000-4000-8000-00000005e001', 201, 1, true, 0,
   timestamptz '2026-01-10 23:50:00+01', timestamptz '2026-01-10 23:50:00+01', 'answered'),
  ('00000000-0000-4000-8000-00000005f001', '00000000-0000-4000-8000-00000005c001',
   '00000000-0000-4000-8000-00000005e001', 202, 1, true, 0,
   timestamptz '2026-01-11 00:10:00+01', timestamptz '2026-01-11 00:10:00+01', 'answered');

select is(
  public.badge_rule_is_met(
    '00000000-0000-4000-8000-00000005c001', '{"type":"streak_days","count":2}'),
  true,
  '23 h 50 puis 00 h 10 à Paris font DEUX jours de suite — en UTC ce serait le même jour, et la série serait perdue'
);

-- Et l'inverse : deux réponses du même jour parisien ne font pas deux jours,
-- même si elles tombent de part et d'autre de minuit UTC.
delete from public.attempts where child_id = '00000000-0000-4000-8000-00000005c001';

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-00000005f001', '00000000-0000-4000-8000-00000005c001',
   '00000000-0000-4000-8000-00000005e001', 203, 1, true, 0,
   timestamptz '2026-06-15 01:30:00+02', timestamptz '2026-06-15 01:30:00+02', 'answered'),
  ('00000000-0000-4000-8000-00000005f001', '00000000-0000-4000-8000-00000005c001',
   '00000000-0000-4000-8000-00000005e001', 204, 1, true, 0,
   timestamptz '2026-06-15 10:00:00+02', timestamptz '2026-06-15 10:00:00+02', 'answered'),
  ('00000000-0000-4000-8000-00000005f001', '00000000-0000-4000-8000-00000005c001',
   '00000000-0000-4000-8000-00000005e001', 205, 1, true, 0,
   timestamptz '2026-06-16 10:00:00+02', timestamptz '2026-06-16 10:00:00+02', 'answered');

select is(
  public.badge_rule_is_met(
    '00000000-0000-4000-8000-00000005c001', '{"type":"streak_days","count":3}'),
  false,
  'Deux réponses le même jour parisien ne fabriquent pas un jour de plus, même à cheval sur minuit UTC'
);

-- ======================================== l'entretien est programmé
-- On nomme les deux tâches attendues au lieu de compter le total : la phase 3a
-- en ajoute une troisième (la purge des révisions de contenu), et un test qui
-- comptait « exactement deux » aurait échoué sans que rien ne soit cassé.
select is(
  (select count(*)::int from public.maintenance_jobs()
    where active
      and jobname in ('overlearn-close-abandoned-sessions', 'overlearn-purge-attempt-details')),
  2,
  'Les deux tâches d''entretien de la phase 2 sont planifiées et actives : une purge que personne n''appelle n''est pas une politique de conservation'
);

select ok(
  exists (select 1 from public.maintenance_jobs()
           where jobname = 'overlearn-purge-attempt-details'),
  'La purge des réponses brutes tourne bien toutes les nuits'
);

select * from finish();
rollback;
