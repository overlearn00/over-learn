-- L'ORDRE DES QUESTIONS D'UNE SÉRIE — il se décide, il ne se tire pas.
--
-- Ce que ces épreuves tiennent : à `created_at` égal, l'ordre suit `code`, la
-- clé éditoriale qu'Aïda écrit, et NON l'identifiant tiré au hasard.
--
-- POURQUOI « DEUX APPELS RENDENT LA MÊME LISTE » N'AURAIT RIEN PROUVÉ. Dans
-- une base donnée, `id` ne bouge plus une fois la ligne écrite : l'ancien tri
-- `(created_at, id)` rendait donc déjà deux fois le même ordre. Ce qui
-- changeait d'un semis à l'autre, c'était QUEL ordre — celui du tirage des
-- uuids. L'épreuve doit donc opposer les deux clés : les uuids sont posés ici
-- dans l'ordre INVERSE des codes, et c'est le code qui doit gagner. Avec
-- l'ancien tri, la première épreuve échoue ; c'est ce qu'on lui demande.
--
-- Le semis de démonstration ne suffit pas à le voir : il donne maintenant un
-- instant distinct à chaque exercice (`supabase/seed.sql`), donc `created_at`
-- départage et `code` ne sert pas. C'est le cas d'un import — un lot entier
-- écrit en un appel, un seul instant pour tout le monde — qui est reproduit
-- ici.
--
-- DEPUIS L'AUDIT DU LOT 2, L'ENTRAÎNEMENT TOURNE. Sans cela, l'exercice du jour
-- reposait chaque jour les mêmes questions, et celles du bout n'arrivaient jamais. Les
-- jamais répondues passent donc d'abord, puis les plus anciennement répondues ; la clé
-- éditoriale ci-dessus ne départage que les égalités. La seconde moitié du fichier le
-- tient, avec ses deux limites : rien ne bouge PENDANT une série, et ni le positionnement
-- ni la compréhension d'un texte ne tournent.
begin;
create extension if not exists pgtap with schema extensions;

select plan(11);

-- ----------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c6a01',
   'authenticated', 'authenticated', 'c6.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c6c01', '00000000-0000-4000-8000-0000000c6a01', 'Lina', 'cm1');

-- DEUX QUESTIONS ÉCRITES DANS LE MÊME INSTANT, comme `content_import` écrit un
-- lot : même `created_at` à la microseconde près. Les identifiants sont posés
-- À CONTRE-SENS des codes — « c6-aaa » porte l'uuid le plus grand — pour que
-- les deux règles possibles donnent deux réponses différentes.
insert into public.exercises (
  id, code, type, subject_code, level_code, text_id,
  content, correct_choice_id, status, created_at
) values
  ('ffffffff-0000-4000-8000-0000000c6e01', 'c6-aaa', 'reformulation', 'francais', 'cm1', null,
   '{"fr":{"prompt":"Celle du code le plus petit.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', timestamptz '2026-12-01 09:00:00+00'),
  ('00000000-0000-4000-8000-0000000c6e02', 'c6-zzz', 'reformulation', 'francais', 'cm1', null,
   '{"fr":{"prompt":"Celle du code le plus grand.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', timestamptz '2026-12-01 09:00:00+00');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at)
values
  ('00000000-0000-4000-8000-0000000c6501', '00000000-0000-4000-8000-0000000c6c01',
   'practice', 'francais', 'cm1', now() - interval '5 minutes');

-- Les deux questions partagent bien leur instant : si ce semis cessait d'être
-- vrai, les épreuves qui suivent ne testeraient plus rien et il vaut mieux
-- l'apprendre ici.
select is(
  (select count(distinct created_at)::int
     from public.exercises
    where code in ('c6-aaa', 'c6-zzz')),
  1,
  'Les deux questions sont écrites dans le MÊME instant, comme un lot importé'
);

-- =================================================== le parent de l'enfant
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c6a01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c6501')
    -> 'items' -> 0 -> 'content' -> 'fr' ->> 'prompt',
  'Celle du code le plus petit.',
  'À instant égal, la première question est celle du CODE le plus petit, pas celle de l''uuid'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c6501')
    ->> 'current_exercise_id',
  'ffffffff-0000-4000-8000-0000000c6e01',
  'La question en cours suit le même ordre : c''est la clé éditoriale qui décide'
);

-- Et l'ordre ne bouge pas d'un appel à l'autre. Cette épreuve-là passait déjà
-- avant le correctif ; elle est gardée parce qu'un futur tri qui s'appuierait
-- sur une valeur recalculée (un `random()`, un `now()`) la ferait tomber.
select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c6501') -> 'items',
  public.practice_session_view('00000000-0000-4000-8000-0000000c6501') -> 'items',
  'Deux appels rendent la même liste, dans le même ordre'
);

-- ================================================== l'entraînement tourne
reset role;
select set_config('request.jwt.claims', '', true);

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c6c02', '00000000-0000-4000-8000-0000000c6a01', 'Rose', '6e');

insert into public.texts (id, slug, title, body, level_code, subject_code, theme_slug, status) values
  ('00000000-0000-4000-8000-0000000c6f01', 'c6-texte', '{"fr":"Texte"}', '{"fr":"Un texte."}',
   '6e', 'maths', (select min(slug) from public.themes), 'published');

-- Trois questions d'entraînement, deux d'un texte, deux de positionnement.
insert into public.exercises (
  id, code, type, subject_code, level_code, text_id,
  content, correct_choice_id, status, created_at
)
select ('00000000-0000-4000-8000-0000000c61' || lpad(n::text, 2, '0'))::uuid,
       code, type::public.exercise_type, 'maths', '6e',
       case when type = 'comprehension' then '00000000-0000-4000-8000-0000000c6f01'::uuid end,
       '{"fr":{"prompt":"Question.",
               "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
               "explanation":"Parce que a."}}',
       'a', 'published', timestamptz '2026-12-01 09:00:00+00'
  from (values
    (1, 'c6-r1', 'reformulation'), (2, 'c6-r2', 'reformulation'), (3, 'c6-r3', 'reformulation'),
    (4, 'c6-t1', 'comprehension'), (5, 'c6-t2', 'comprehension'),
    (6, 'c6-p1', 'positioning'), (7, 'c6-p2', 'positioning')
  ) as q (n, code, type);

-- L'historique de Rose. Avant-hier : r1. Hier : r3, et t1. Une question SAUTÉE n'est pas
-- une question répondue : r2 l'a été hier, elle reste à poser d'abord.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, text_id, started_at, ended_at)
values
  ('00000000-0000-4000-8000-0000000c6511', '00000000-0000-4000-8000-0000000c6c02',
   'practice', 'maths', '6e', null, now() - interval '2 days 1 hour', now() - interval '2 days'),
  ('00000000-0000-4000-8000-0000000c6512', '00000000-0000-4000-8000-0000000c6c02',
   'practice', 'maths', '6e', null, now() - interval '1 day 1 hour', now() - interval '1 day'),
  ('00000000-0000-4000-8000-0000000c6513', '00000000-0000-4000-8000-0000000c6c02',
   'placement', 'maths', '6e', null, now() - interval '1 day 1 hour', now() - interval '1 day'),
  -- Les trois séries ouvertes qu'on regarde, et une ouverte sur un AUTRE appareil.
  ('00000000-0000-4000-8000-0000000c6521', '00000000-0000-4000-8000-0000000c6c02',
   'practice', 'maths', '6e', null, now() - interval '10 minutes', null),
  ('00000000-0000-4000-8000-0000000c6522', '00000000-0000-4000-8000-0000000c6c02',
   'practice', 'maths', '6e', '00000000-0000-4000-8000-0000000c6f01', now() - interval '10 minutes', null),
  ('00000000-0000-4000-8000-0000000c6523', '00000000-0000-4000-8000-0000000c6c02',
   'placement', 'maths', '6e', null, now() - interval '10 minutes', null),
  ('00000000-0000-4000-8000-0000000c6524', '00000000-0000-4000-8000-0000000c6c02',
   'practice', 'maths', '6e', null, now() - interval '8 minutes', null);

create function pg_temp.past(p_session text, p_n integer, p_at timestamptz, p_outcome text default 'answered')
returns void language sql as $fn$
  insert into public.attempts (
    session_id, child_id, exercise_id, item_index, attempt_no, outcome, is_correct,
    answer, hints_used, started_at, answered_at
  ) values (
    ('00000000-0000-4000-8000-0000000c65' || p_session)::uuid,
    '00000000-0000-4000-8000-0000000c6c02',
    ('00000000-0000-4000-8000-0000000c61' || lpad(p_n::text, 2, '0'))::uuid,
    0, 1, p_outcome::public.attempt_outcome, p_outcome = 'answered',
    null, 0, p_at, p_at)
$fn$;

select pg_temp.past('11', 1, now() - interval '2 days');
select pg_temp.past('12', 3, now() - interval '1 day');
select pg_temp.past('12', 2, now() - interval '1 day', 'skipped');
select pg_temp.past('12', 4, now() - interval '1 day');
select pg_temp.past('13', 6, now() - interval '1 day');

select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000c6a01","role":"authenticated"}',
  true
);

create function pg_temp.codes(p_session text) returns text[] language sql as $fn$
  select array_agg((select code from public.exercises where id = (item ->> 'id')::uuid)
                   order by rank)
    from jsonb_array_elements(
      public.practice_session_view(('00000000-0000-4000-8000-0000000c65' || p_session)::uuid) -> 'items'
    ) with ordinality as i (item, rank)
$fn$;

select is(
  pg_temp.codes('21'), array['c6-r2', 'c6-t2', 'c6-r1', 'c6-r3', 'c6-t1'],
  'Les jamais répondues d''abord, puis la plus anciennement répondue, puis le code'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c6521') ->> 'current_exercise_id',
  '00000000-0000-4000-8000-0000000c6102',
  'Et la question en cours est la première de cet ordre'
);

select is(
  pg_temp.codes('22'), array['c6-t1', 'c6-t2'],
  'Les questions d''un texte gardent leur ordre : elles suivent le récit'
);

select is(
  pg_temp.codes('23'), array['c6-p1', 'c6-p2'],
  'Le positionnement garde le sien'
);

-- ------------------------------------------ rien ne bouge pendant la série
select pg_temp.past('21', 2, now() - interval '5 minutes');
select is(
  pg_temp.codes('21'), array['c6-r2', 'c6-t2', 'c6-r1', 'c6-r3', 'c6-t1'],
  'Répondre dans la série ne change pas son ordre : la reprendre non plus'
);

select pg_temp.past('24', 5, now() - interval '4 minutes');
select is(
  pg_temp.codes('21'), array['c6-r2', 'c6-t2', 'c6-r1', 'c6-r3', 'c6-t1'],
  'Répondre dans une autre série, sur un autre appareil, non plus'
);

select ok(
  (select bool_and((item ->> 'position')::integer = rank)
     from jsonb_array_elements(
       public.practice_session_view('00000000-0000-4000-8000-0000000c6521') -> 'items'
     ) with ordinality as i (item, rank)),
  'La base numérote dans le même ordre : les clients ne trient rien'
);

select * from finish();
rollback;
