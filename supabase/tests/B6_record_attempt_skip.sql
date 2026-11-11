-- UNE QUESTION RETIRÉE EN COURS DE SÉRIE NE BLOQUE PLUS L'ENFANT.
--
-- Défaut bloquant de la recette manuelle du 11 novembre 2026 (n° 1). Si Aïda
-- dépublie ou archive un exercice pendant qu'un enfant est dessus, la base
-- refuse la tentative (OL012) — et elle a raison : on ne note personne sur une
-- question retirée. Mais l'écran n'avait alors plus qu'une sortie, « Terminer »,
-- qui abandonnait TOUTE la série.
--
-- Ce que ces tests cherchent à casser :
--   * noter un enfant sur un exercice qui n'est plus publié ;
--   * laisser une question sautée entrer dans les chiffres ;
--   * accepter un geste sur un exercice qui n'a jamais existé ;
--   * bloquer un saut parce que les essais sont épuisés — ce qui ramènerait
--     exactement l'impasse qu'on corrige ;
--   * compter un saut comme un essai consommé (audit de la PR 26, point 4) :
--     il mangerait un essai, décalerait le numéro de la réponse suivante —
--     donc « trouvée du premier coup » — et révélerait la bonne réponse plus
--     tôt que prévu.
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
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b6a01',
   'authenticated', 'authenticated', 'skip.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b6c01', '00000000-0000-4000-8000-0000000b6a01', 'Nour', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000b6e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q1.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000b6e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Q2.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Celle qui sera sautée PUIS répondue : le saut ne doit lui coûter aucun
  -- essai (audit de la PR 26, point 4).
  ('00000000-0000-4000-8000-0000000b6e03', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Sautee puis repondue.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b6501', '00000000-0000-4000-8000-0000000b6c01',
   'practice', 'francais', 'ce2', now());

-- ------------------------------------------------- le parent, devant l'écran
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b6a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- La première question se répond normalement : le décor est sain.
select is(
  (public.record_attempt(
     '00000000-0000-4000-8000-0000000b6501',
     '00000000-0000-4000-8000-0000000b6e01',
     'a'
   ) ->> 'is_correct')::boolean,
  true,
  'Une question publiée se répond, et la bonne réponse est reconnue'
);

-- --- Aïda dépublie la seconde pendant que l'enfant est dessus -------------
reset role;
update public.exercises
   set status = 'draft'
 where id = '00000000-0000-4000-8000-0000000b6e02';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b6a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000b6501',
      '00000000-0000-4000-8000-0000000b6e02',
      'a'
    )$$,
  'OL012',
  null,
  'On ne NOTE pas un enfant sur un exercice qui n''est plus publié (OL012)'
);

-- CE QUI CHANGE : le même exercice se SAUTE.
select is(
  public.record_attempt(
    '00000000-0000-4000-8000-0000000b6501',
    '00000000-0000-4000-8000-0000000b6e02',
    null,
    0, 0, null, 'skipped'
  ) ->> 'outcome',
  'skipped',
  'Le même exercice dépublié peut être SAUTÉ : la série continue'
);

-- Sauter n'est pas répondre : aucun choix n'est enregistré.
reset role;
select is(
  (select answer from public.attempts
    where session_id = '00000000-0000-4000-8000-0000000b6501'
      and exercise_id = '00000000-0000-4000-8000-0000000b6e02'),
  null,
  'Une question sautée ne porte aucune réponse'
);

select is(
  (select answered_at from public.attempts
    where session_id = '00000000-0000-4000-8000-0000000b6501'
      and exercise_id = '00000000-0000-4000-8000-0000000b6e02'),
  null,
  'Et aucune heure de réponse : elle n''a pas été répondue'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b6a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- L'écran de fin ne compte que les questions RÉPONDUES. La question sautée
-- n'y entre pas : c'est ce que le brief demande, et c'est déjà la règle de
-- `child_metrics` — ce test la verrouille.
select is(
  (public.child_metrics(
     '00000000-0000-4000-8000-0000000b6c01',
     '00000000-0000-4000-8000-0000000b6501'
   ) ->> 'exercises_attempted')::integer,
  1,
  'Une question sautée ne compte pas dans les questions commencées'
);

-- Un exercice qui n'a JAMAIS existé reste un refus : sauter n'ouvre pas la
-- porte à n'importe quel identifiant.
select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000b6501',
      '00000000-0000-4000-8000-00000000dead',
      null,
      0, 0, null, 'skipped'
    )$$,
  'OL012',
  null,
  'Sauter un exercice inexistant est refusé (OL012)'
);

-- Le plafond d'essais ne ferme pas le saut : deux réponses ratées sur la
-- première question, puis on la saute quand même. Sans cela, l'enfant
-- retomberait dans l'impasse par un autre chemin.
select lives_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000b6501',
      '00000000-0000-4000-8000-0000000b6e01',
      null,
      0, 0, null, 'skipped'
    )$$,
  'Une question dont les essais sont épuisés peut encore être sautée'
);

-- ======================= UN SAUT N'EST PAS UN ESSAI (audit PR 26, point 4)
-- Une question neuve, sautée puis répondue. Avant, le saut occupait le premier
-- essai : la réponse devenait la deuxième, « trouvée du premier coup » était
-- perdue, et un essai de moins restait.
select is(
  public.record_attempt(
    '00000000-0000-4000-8000-0000000b6501',
    '00000000-0000-4000-8000-0000000b6e03',
    null, 0, 0, null, 'skipped'
  ) ->> 'outcome',
  'skipped',
  'Une question publiée peut être sautée aussi : c''est le même geste'
);

-- La bonne réponse n'est PAS révélée par un saut : la question n'a pas été
-- réglée, elle a été écartée.
select is(
  public.settled_exercise_answer(
    '00000000-0000-4000-8000-0000000b6501',
    '00000000-0000-4000-8000-0000000b6e03'
  ),
  null,
  'Un saut ne révèle pas la bonne réponse : ce n''est pas un essai consommé'
);

select is(
  (public.record_attempt(
     '00000000-0000-4000-8000-0000000b6501',
     '00000000-0000-4000-8000-0000000b6e03',
     'b'
   ) ->> 'attempt_no')::integer,
  1,
  'La réponse qui suit un saut est le PREMIER essai, pas le second'
);

select is(
  (public.record_attempt(
     '00000000-0000-4000-8000-0000000b6501',
     '00000000-0000-4000-8000-0000000b6e03',
     'a'
   ) ->> 'attempt_no')::integer,
  2,
  'Et le second essai reste possible : le saut n''en a mangé aucun'
);

-- L'ÉTAT DE LA SÉRIE compte la même chose que le reste : trois lignes sur
-- cette question, dont un saut, donc DEUX essais.
select is(
  (select (item ->> 'tries')::integer
     from jsonb_array_elements(
            public.attempt_session_state('00000000-0000-4000-8000-0000000b6501') -> 'items'
          ) as item
    where item ->> 'exercise_id' = '00000000-0000-4000-8000-0000000b6e03'),
  2,
  'L''état de la série compte deux essais, pas trois : le saut n''en est pas un'
);

select is(
  (select (item ->> 'skipped')::boolean
     from jsonb_array_elements(
            public.attempt_session_state('00000000-0000-4000-8000-0000000b6501') -> 'items'
          ) as item
    where item ->> 'exercise_id' = '00000000-0000-4000-8000-0000000b6e02'),
  true,
  'Et il dit qu''une question a été sautée : l''écran ne la repose pas'
);

select * from finish();
rollback;
