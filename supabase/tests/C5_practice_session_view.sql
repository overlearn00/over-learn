-- `practice_session_view` — la série se conclut en SQL, et elle se garde seule.
--
-- Trois conclusions vivaient dans chaque client ; elles vivent maintenant ici.
-- Ces épreuves les tentent par la porte publique (REST), avec le rôle d'un
-- parent authentifié, parce qu'une règle qui ne tient que dans un écran ne
-- protège que cet écran.
--
-- Chaque règle est testée EN TENTANT DE LA CONTOURNER : la série d'une autre
-- famille, un brouillon, un exercice dépublié en cours de route, un plafond
-- d'essais changé sous les pieds du client.
begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

-- ----------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c5a01',
   'authenticated', 'authenticated', 'c5.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c5a02',
   'authenticated', 'authenticated', 'c5.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c5c01', '00000000-0000-4000-8000-0000000c5a01', 'Lina', 'ce2'),
  ('00000000-0000-4000-8000-0000000c5c02', '00000000-0000-4000-8000-0000000c5a02', 'Noé', 'ce2');

insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status) values
  ('00000000-0000-4000-8000-0000000c5d01', 'c5-texte', 'francais', 'ce2', 'vie-quotidienne',
   '{"fr":"Le marché"}', '{"fr":"Lina va au marché."}', 'published');

-- Cinq exercices : deux reformulations publiées, un brouillon, un
-- positionnement dans une AUTRE matière, et une compréhension rattachée au
-- texte. La série de matière pose les trois questions publiées de français :
-- une série sans texte ne filtre pas sur le texte, et le web ne le fait pas
-- davantage.
insert into public.exercises (
  id, type, subject_code, level_code, text_id, content, correct_choice_id, status, created_at
) values
  ('00000000-0000-4000-8000-0000000c5e01', 'reformulation', 'francais', 'ce2', null,
   '{"fr":{"prompt":"Première question.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', now() - interval '3 hours'),
  ('00000000-0000-4000-8000-0000000c5e02', 'reformulation', 'francais', 'ce2', null,
   '{"fr":{"prompt":"Deuxième question.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', now() - interval '2 hours'),
  ('00000000-0000-4000-8000-0000000c5e03', 'reformulation', 'francais', 'ce2', null,
   '{"fr":{"prompt":"Brouillon, invisible.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Invisible."}}',
   'a', 'draft', now() - interval '1 hour'),
  ('00000000-0000-4000-8000-0000000c5e04', 'positioning', 'maths', 'ce2', null,
   '{"fr":{"prompt":"Question de positionnement.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', now() - interval '1 hour'),
  ('00000000-0000-4000-8000-0000000c5e05', 'comprehension', 'francais', 'ce2',
   '00000000-0000-4000-8000-0000000c5d01',
   '{"fr":{"prompt":"Question sur le texte.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published', now() - interval '30 minutes');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, text_id, started_at)
values
  ('00000000-0000-4000-8000-0000000c5501', '00000000-0000-4000-8000-0000000c5c01',
   'practice', 'francais', 'ce2', null, now() - interval '10 minutes'),
  ('00000000-0000-4000-8000-0000000c5502', '00000000-0000-4000-8000-0000000c5c01',
   'placement', null, 'ce2', null, now() - interval '9 minutes'),
  ('00000000-0000-4000-8000-0000000c5503', '00000000-0000-4000-8000-0000000c5c01',
   'practice', 'francais', 'ce2', '00000000-0000-4000-8000-0000000c5d01', now() - interval '8 minutes'),
  ('00000000-0000-4000-8000-0000000c5504', '00000000-0000-4000-8000-0000000c5c01',
   'practice', 'francais', 'ce2', null, now() - interval '7 minutes');

-- La quatrième série est CLOSE : l'enfant s'est arrêté avant la fin.
update public.attempt_sessions
   set ended_at = now() - interval '6 minutes'
 where id = '00000000-0000-4000-8000-0000000c5504';

-- =================================================== le parent de l'enfant
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c5a01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  (public.practice_session_view('00000000-0000-4000-8000-0000000c5501') ->> 'total')::int,
  3,
  'Une série d''entraînement pose les questions PUBLIÉES de sa matière, jamais un brouillon'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5501')
    ->> 'current_exercise_id',
  '00000000-0000-4000-8000-0000000c5e01',
  'La question en cours est la PREMIÈRE non réglée, dans l''ordre de la base'
);

select is(
  (public.practice_session_view('00000000-0000-4000-8000-0000000c5501')
    -> 'items' -> 0 ->> 'settled')::boolean,
  false,
  'Une question jamais tentée n''est pas réglée'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5501')
    -> 'items' -> 0 -> 'content' -> 'fr' ->> 'prompt',
  'Première question.',
  'La vue rend le contenu que l''écran affiche : il n''y a plus deux appels à accorder'
);

-- LA BONNE RÉPONSE N'EST JAMAIS RENDUE : elle ne se demande qu'à
-- `settled_exercise_answer`, et seulement sur une question réglée.
select ok(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5501')::text
    not ilike '%correct_choice%',
  'La vue ne laisse pas fuir la bonne réponse'
);

select is(
  (public.practice_session_view('00000000-0000-4000-8000-0000000c5502') ->> 'total')::int,
  1,
  'Un POSITIONNEMENT ne pose que des questions de ce type, toutes matières confondues'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5502')
    ->> 'current_exercise_id',
  '00000000-0000-4000-8000-0000000c5e04',
  'Et c''est bien la question de positionnement, pas une question d''entraînement'
);

select is(
  (public.practice_session_view('00000000-0000-4000-8000-0000000c5503') ->> 'total')::int,
  1,
  'Une série rattachée à un TEXTE ne pose que les questions de ce texte'
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5504')
    ->> 'current_exercise_id',
  null::text,
  'Une série CLOSE n''a plus de question en cours, même s''il restait des questions à poser'
);

-- ------------------------------------- ce que les essais changent, et le plafond
set local role postgres;

-- Un premier essai raté sur la première question : elle n'est pas réglée tant
-- qu'il reste un essai.
insert into public.attempts (
  session_id, child_id, exercise_id, attempt_no, answer, is_correct, started_at, answered_at
) values
  ('00000000-0000-4000-8000-0000000c5501', '00000000-0000-4000-8000-0000000c5c01',
   '00000000-0000-4000-8000-0000000c5e01', 1, '{"choice_id":"b"}', false,
   now() - interval '5 minutes', now() - interval '5 minutes');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c5a01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5501')
    ->> 'current_exercise_id',
  '00000000-0000-4000-8000-0000000c5e01',
  'Un essai raté ne règle rien tant qu''il reste un essai : la question reste en cours'
);

-- LE PLAFOND VIENT DE `app_settings`, ET IL SE VOIT. Les mêmes essais, un
-- plafond plus bas, et la conclusion change — sans qu'aucun client ne bouge.
set local role postgres;
update public.app_settings set value = '1' where key = 'attempts_max_tries_per_item';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c5a01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  public.practice_session_view('00000000-0000-4000-8000-0000000c5501')
    ->> 'current_exercise_id',
  '00000000-0000-4000-8000-0000000c5e02',
  'Plafond à 1 : le même essai raté règle la question, et la série passe à la suivante'
);

set local role postgres;
update public.app_settings set value = '2' where key = 'attempts_max_tries_per_item';

-- ------------------------------------- une question dépubliée en cours de série
update public.exercises
   set status = 'draft'
 where id = '00000000-0000-4000-8000-0000000c5e01';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c5a01',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  (public.practice_session_view('00000000-0000-4000-8000-0000000c5501') ->> 'total')::int,
  2,
  'Une question dépubliée pendant la série SORT de la liste, même déjà tentée'
);

-- La question dépubliée N'EST PAS REPUBLIÉE ici, et c'est une leçon de la base
-- elle-même : publier passe par une garde de rôle (« Votre rôle ne permet pas
-- de publier »), que même `postgres` ne contourne pas tant que la session parle
-- avec les revendications d'un parent. Rien de ce qui suit n'en a besoin — et
-- tout ce fichier finit par un `rollback`.

-- ================================================= une autre famille, jamais
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c5a02',
    'role', 'authenticated'
  )::text,
  true
);

select throws_ok(
  $$select public.practice_session_view('00000000-0000-4000-8000-0000000c5501')$$,
  'OL010',
  null,
  'La série d''un enfant d''une autre famille ne rend rien, et le refus ne dit pas si elle existe'
);

select throws_ok(
  $$select public.practice_session_view('00000000-0000-4000-8000-0000000c5f00')$$,
  'OL010',
  null,
  'Une série inventée est refusée par le MÊME code : on ne distingue pas l''inconnue de l''interdite'
);

select * from finish();
rollback;
