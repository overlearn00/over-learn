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
begin;
create extension if not exists pgtap with schema extensions;

select plan(4);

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

select * from finish();
rollback;
