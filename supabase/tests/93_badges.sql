-- Phase 2b : badges dont la règle est une donnée.
--
-- Ce que ces tests cherchent à casser : s'accorder un badge sans le mériter,
-- écrire une règle que personne ne saura évaluer, et lire les badges d'une
-- autre famille.
begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000002b001',
   'authenticated', 'authenticated', 'phase2b.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000002b002',
   'authenticated', 'authenticated', 'phase2b.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000002d001', '00000000-0000-4000-8000-00000002b001', 'Awa', 'ce2'),
  ('00000000-0000-4000-8000-00000002d002', '00000000-0000-4000-8000-00000002b002', 'Tim', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-00000002f001', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question de test.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published');

-- Et douze autres : un badge compte des QUESTIONS différentes (ADR 0101), donc il en faut
-- dix pour les badges de dix. Refaire la même est éprouvé dans Z2.
insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
)
select ('00000000-0000-4000-8000-00000002f1' || lpad(g::text, 2, '0'))::uuid,
       'reformulation', 'francais', 'ce2',
       '{"fr":{"prompt":"Question de test.",
               "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
               "explanation":"Parce que a."}}',
       'a', 'published'
  from generate_series(1, 12) as g;

-- ================================================ la règle est une donnée
select is(
  (select count(*)::int from public.badges where rule is null),
  0,
  'Tous les badges livrés portent leur condition : un badge sans règle ne tomberait jamais'
);

select throws_ok(
  $$insert into public.badges (code, label, description, icon_name, status, rule)
    values ('regle-inventee', '{"fr":"X"}', '{"fr":"X"}', 'x', 'published',
            '{"type":"nombre_de_sourires","count":3}')$$,
  '23514',
  null,
  'Un type de règle inconnu est refusé à l''écriture : il serait accepté puis jamais évalué'
);

select throws_ok(
  $$insert into public.badges (code, label, description, icon_name, status, rule)
    values ('maitrise-sans-plancher', '{"fr":"X"}', '{"fr":"X"}', 'x', 'published',
            '{"type":"subject_mastery","subject_code":"francais","threshold_pct":80}')$$,
  '23514',
  null,
  'Une maîtrise sans plancher de réponses est refusée : 100 % sur deux questions ne veut rien dire'
);

-- ===================================================== attribution
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002b001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d001'),
  0,
  'Préalable : aucun badge avant la première réponse'
);

-- Une bonne réponse suffit pour le premier badge.
select lives_ok(
  $$select public.record_attempt(
      public.start_attempt_session('00000000-0000-4000-8000-00000002d001', 'practice'),
      '00000000-0000-4000-8000-00000002f001', 'a')$$,
  'Une première réponse juste est enregistrée'
);

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d001'
      and badge_code = 'premier-exercice'),
  1,
  'Le badge « premier pas » tombe tout seul : l''attribution appartient à la base'
);

-- Dix questions réussies sans indice : deux badges de plus.
do $$
begin
  for i in 1..10 loop
    perform public.record_attempt(
      public.start_attempt_session('00000000-0000-4000-8000-00000002d001', 'practice'),
      ('00000000-0000-4000-8000-00000002f1' || lpad(i::text, 2, '0'))::uuid, 'a');
  end loop;
end;
$$;

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d001'
      and badge_code in ('dix-bonnes-reponses', 'dix-sans-aide')),
  2,
  'Dix bonnes réponses sans indice déclenchent les deux badges correspondants'
);

-- Avec un indice, le badge « sans aide » ne serait pas tombé : on le vérifie
-- sur un autre enfant, avec des réponses justes mais aidées.
set local role postgres;
insert into public.attempt_sessions (id, child_id, kind, started_at)
values ('00000000-0000-4000-8000-00000002a0f1',
        '00000000-0000-4000-8000-00000002d002', 'practice', now());

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
)
select '00000000-0000-4000-8000-00000002a0f1',
       '00000000-0000-4000-8000-00000002d002',
       ('00000000-0000-4000-8000-00000002f1' || lpad(g::text, 2, '0'))::uuid,
       0, 1, true, 1, now(), now(), 'answered'
  from generate_series(1, 12) as g;

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d002'
      and badge_code = 'dix-sans-aide'),
  0,
  'Douze bonnes réponses AVEC indice ne donnent pas le badge « sans aide »'
);

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d002'
      and badge_code = 'dix-bonnes-reponses'),
  1,
  'Mais elles donnent bien le badge des dix bonnes réponses'
);

-- ===================================================== série de jours
-- Trois jours distincts et consécutifs, posés directement : simuler trois jours
-- par l'interface demanderait trois jours.
set local role postgres;
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
)
select '00000000-0000-4000-8000-00000002a0f1',
       '00000000-0000-4000-8000-00000002d002',
       '00000000-0000-4000-8000-00000002f001', 100 + g, 1, true, 0,
       now() - make_interval(days => g), now() - make_interval(days => g), 'answered'
  from generate_series(1, 3) as g;

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d002'
      and badge_code = 'trois-jours'),
  1,
  'Trois jours consécutifs avec au moins une réponse donnent le badge de série'
);

-- ===================================================== ce qui est interdit
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002b001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$insert into public.student_badges (child_id, badge_code, awarded_at)
    values ('00000000-0000-4000-8000-00000002d001', 'francais-solide', now())$$,
  '42501',
  null,
  'Un client ne s''accorde pas un badge : ce serait vider le geste de son sens'
);

select throws_ok(
  $$select public.award_badges('00000000-0000-4000-8000-00000002d001')$$,
  '42501',
  null,
  'Un client ne déclenche pas l''attribution'
);

select throws_ok(
  $$select public.badge_rule_is_met('00000000-0000-4000-8000-00000002d001', '{"type":"correct_answers","count":1}')$$,
  '42501',
  null,
  'Un client n''évalue pas une règle de badge pour son compte'
);

-- Les badges d'une autre famille restent invisibles.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002b002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.student_badges
    where child_id = '00000000-0000-4000-8000-00000002d001'),
  0,
  'Une famille ne lit pas les badges d''une autre'
);

select * from finish();
rollback;
