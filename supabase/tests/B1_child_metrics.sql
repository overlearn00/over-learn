-- LES CHIFFRES D'UN ENFANT : une seule définition, et elle compte des QUESTIONS.
--
-- Ce fichier rejoue exactement la situation relevée à la revue de la phase D :
-- une série de deux questions, la première ratée puis réussie, la seconde
-- réussie du premier coup. L'écran de fin annonçait « 2 bonnes réponses sur 2 »
-- et la page de progression « Questions répondues 3 ». Trois lignes dans
-- `attempts`, deux questions : les deux écrans comptaient une chose
-- différente, et aucun ne le disait.
--
-- Ce que ces tests cherchent à casser :
--   * compter des essais là où l'on parle de questions ;
--   * voir les chiffres de l'enfant d'une autre famille ;
--   * passer une série qui n'appartient pas au profil demandé ;
--   * laisser `child_progress` dériver de `child_metrics`.
--
-- Les tentatives sont posées DIRECTEMENT, en tant que `postgres`. C'est voulu :
-- l'objet du test est l'arithmétique de la fonction, et seule une insertion
-- directe permet d'écrire au caractère près la combinaison d'essais à mesurer.
-- Que les clients ne puissent PAS écrire dans `attempts` est prouvé ailleurs
-- (50_privileges.sql, 92_attempts_and_themes.sql).
begin;
create extension if not exists pgtap with schema extensions;

select plan(18);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b1a01',
   'authenticated', 'authenticated', 'metrics.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b1a02',
   'authenticated', 'authenticated', 'metrics.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b1c01', '00000000-0000-4000-8000-0000000b1a01', 'Lina', 'ce2'),
  ('00000000-0000-4000-8000-0000000b1c02', '00000000-0000-4000-8000-0000000b1a02', 'Tom', 'ce2'),
  -- Un enfant à part pour le cas de l'audit (point 5) : ses chiffres ne se
  -- mêlent pas à ceux de Lina.
  ('00000000-0000-4000-8000-0000000b1c03', '00000000-0000-4000-8000-0000000b1a01', 'Rejoue', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000b1e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q1.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Une REFORMULATION et non une compréhension : un exercice de compréhension
  -- publié doit être rattaché à un texte publié, et ce décor n'a pas besoin
  -- d'un texte pour mesurer une arithmétique.
  ('00000000-0000-4000-8000-0000000b1e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q2.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000b1e03', 'reformulation', 'maths', 'ce2',
   '{"fr":{"prompt":"Q3.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b1501', '00000000-0000-4000-8000-0000000b1c01',
   'practice', 'francais', 'ce2', now()),
  ('00000000-0000-4000-8000-0000000b1502', '00000000-0000-4000-8000-0000000b1c01',
   'practice', 'maths', 'ce2', now()),
  -- La série d'une AUTRE famille : elle ne doit jamais entrer dans un calcul.
  ('00000000-0000-4000-8000-0000000b1503', '00000000-0000-4000-8000-0000000b1c02',
   'practice', 'francais', 'ce2', now());

-- SÉRIE 1 — deux questions, TROIS essais. C'est le cas du rapport de revue.
insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  -- Q1 : ratée, puis réussie au second essai.
  ('00000000-0000-4000-8000-0000000b1501', '00000000-0000-4000-8000-0000000b1c01',
   '00000000-0000-4000-8000-0000000b1e01', 0, 1, false, 0, now(), now(), 'answered'),
  ('00000000-0000-4000-8000-0000000b1501', '00000000-0000-4000-8000-0000000b1c01',
   '00000000-0000-4000-8000-0000000b1e01', 0, 2, true, 0, now(), now(), 'answered'),
  -- Q2 : réussie du premier coup.
  ('00000000-0000-4000-8000-0000000b1501', '00000000-0000-4000-8000-0000000b1c01',
   '00000000-0000-4000-8000-0000000b1e02', 0, 1, true, 0, now(), now(), 'answered'),
  -- SÉRIE 2 — une question de maths, réussie du premier coup MAIS avec deux
  -- indices : « sans aide » doit l'exclure, « réussie » doit la compter.
  ('00000000-0000-4000-8000-0000000b1502', '00000000-0000-4000-8000-0000000b1c01',
   '00000000-0000-4000-8000-0000000b1e03', 0, 1, true, 2, now(), now(), 'answered');

-- LE CAS DE L'AUDIT (point 5). « Rejoue » rate Q1 deux fois en série 1 — la
-- bonne réponse lui est alors révélée — puis la trouve du premier coup en
-- série 2, le lendemain. Trouvée : oui. Du premier coup : non.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b1511', '00000000-0000-4000-8000-0000000b1c03',
   'practice', 'francais', 'ce2', now() - interval '1 day'),
  ('00000000-0000-4000-8000-0000000b1512', '00000000-0000-4000-8000-0000000b1c03',
   'practice', 'francais', 'ce2', now());

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b1511', '00000000-0000-4000-8000-0000000b1c03',
   '00000000-0000-4000-8000-0000000b1e01', 0, 1, false, 0,
   now() - interval '1 day', now() - interval '1 day', 'answered'),
  ('00000000-0000-4000-8000-0000000b1511', '00000000-0000-4000-8000-0000000b1c03',
   '00000000-0000-4000-8000-0000000b1e01', 0, 2, false, 0,
   now() - interval '1 day', now() - interval '1 day' + interval '1 minute', 'answered'),
  ('00000000-0000-4000-8000-0000000b1512', '00000000-0000-4000-8000-0000000b1c03',
   '00000000-0000-4000-8000-0000000b1e01', 0, 1, true, 0, now(), now(), 'answered');

-- Le décor, dit en chiffres : quatre essais pour trois questions. Tout le
-- correctif tient dans cet écart.
select is(
  (select count(*)::int from public.attempts
    where child_id = '00000000-0000-4000-8000-0000000b1c01'),
  4,
  'Le décor porte bien QUATRE essais : sans cet écart, le test ne prouverait rien'
);

-- ========================================== ce que voit le parent du profil
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b1a01', 'role', 'authenticated')::text,
  true
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'exercises_attempted')::int,
  3,
  'TROIS questions commencées, pas quatre : l''unité est la question, jamais l''essai'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'solved')::int,
  3,
  'Trois questions trouvées : une bonne réponse au second essai reste une bonne réponse'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'solved_first_try')::int,
  2,
  'Deux du premier coup : la question ratée puis réussie n''en fait pas partie'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'solved_without_hints')::int,
  2,
  'Deux sans aide : la question réussie avec deux indices est exclue, pas la réussite'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'hints_used')::int,
  2,
  'Deux indices consultés en tout'
);

-- ========================================== une seule série
select is(
  (public.child_metrics(
     '00000000-0000-4000-8000-0000000b1c01',
     '00000000-0000-4000-8000-0000000b1501') ->> 'exercises_attempted')::int,
  2,
  'Restreinte à la première série : deux questions, et c''est ce qu''annonce l''écran de fin'
);

select is(
  (public.child_metrics(
     '00000000-0000-4000-8000-0000000b1c01',
     '00000000-0000-4000-8000-0000000b1501') ->> 'solved_first_try')::int,
  1,
  'Une seule du premier coup dans cette série : la même arithmétique, restreinte'
);

-- ========================================== par matière
select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01')
     #>> '{by_subject,francais,attempted}')::int,
  2,
  'Deux questions de français : la barre de la matière compte des questions elle aussi'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01')
     #>> '{by_subject,maths,solved}')::int,
  1,
  'Une question de maths trouvée'
);

-- ========================================== réponse révélée, puis refaite
select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c03') ->> 'solved')::int,
  1,
  'Ratée deux fois puis trouvée le lendemain : la question est trouvée'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c03') ->> 'solved_first_try')::int,
  0,
  'Mais PAS du premier coup : la réponse lui avait été révélée en série 1, seule la première série compte'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c03') ->> 'solved_without_hints')::int,
  0,
  'Ni « sans aide » : même règle, la première série où la question a été posée'
);

select is(
  (public.child_metrics(
     '00000000-0000-4000-8000-0000000b1c03',
     '00000000-0000-4000-8000-0000000b1512') ->> 'solved_first_try')::int,
  0,
  'Restreinte à la série 2, la question n''y est toujours pas « du premier coup » : la première série se lit sur tout l''historique'
);

-- ========================================== child_progress ne dérive plus
select is(
  (public.child_progress('00000000-0000-4000-8000-0000000b1c01') ->> 'answered')::int,
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'exercises_attempted')::int,
  'Le suivi parental annonce le MÊME nombre de questions que l''élève : une seule définition'
);

select is(
  (public.child_progress('00000000-0000-4000-8000-0000000b1c01') ->> 'correct')::int,
  (public.child_metrics('00000000-0000-4000-8000-0000000b1c01') ->> 'solved')::int,
  'Et les mêmes bonnes réponses : child_progress délègue, elle ne recompte pas'
);

-- ========================================== ce qu'on ne peut pas demander
select throws_ok(
  $$select public.child_metrics('00000000-0000-4000-8000-0000000b1c02')$$,
  'OL010',
  null,
  'Les chiffres de l''enfant d''une autre famille ne sortent pas, même par cette fonction'
);

select throws_ok(
  $$select public.child_metrics(
      '00000000-0000-4000-8000-0000000b1c01',
      '00000000-0000-4000-8000-0000000b1503')$$,
  'OL010',
  null,
  'Une série d''un autre profil est refusée : posséder un profil ne donne pas accès aux séries des autres'
);

select * from finish();
rollback;
