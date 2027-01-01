-- UN TEST PASSÉ PORTE AU MOINS UNE RÉPONSE (audit, lot 2).
--
-- Ce que ces tests cherchent à casser : annoncer un test ouvert puis abandonné ; cacher un
-- test répondu parce qu'un test vide l'a suivi ; lire celui d'une autre famille.
begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b0a01',
   'authenticated', 'authenticated', 'positionnement.a@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b0a02',
   'authenticated', 'authenticated', 'positionnement.b@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b0c01', '00000000-0000-4000-8000-0000000b0a01', 'Inès', 'ce2'),
  ('00000000-0000-4000-8000-0000000b0c02', '00000000-0000-4000-8000-0000000b0a01', 'Noé', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000b0e01', 'positioning', 'francais', 'ce2',
   '{"fr":{"prompt":"Une question.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'published');

insert into public.attempt_sessions (id, child_id, kind, level_code, started_at, ended_at, result) values
  -- Inès : un test répondu et marqué « abandonné », puis un test vide plus récent, puis un
  -- entraînement, puis un test encore ouvert.
  ('00000000-0000-4000-8000-0000000b0501', '00000000-0000-4000-8000-0000000b0c01', 'placement', 'ce2',
   '2026-12-01T10:00:00Z', '2026-12-01T10:20:00Z', '{"abandoned":true}'),
  ('00000000-0000-4000-8000-0000000b0502', '00000000-0000-4000-8000-0000000b0c01', 'placement', 'ce2',
   '2026-12-02T10:00:00Z', '2026-12-02T10:20:00Z', '{"abandoned":true}'),
  ('00000000-0000-4000-8000-0000000b0503', '00000000-0000-4000-8000-0000000b0c01', 'practice', 'ce2',
   '2026-12-03T10:00:00Z', '2026-12-03T10:20:00Z', '{}'),
  ('00000000-0000-4000-8000-0000000b0504', '00000000-0000-4000-8000-0000000b0c01', 'placement', 'ce2',
   '2026-12-04T10:00:00Z', null, '{}'),
  -- Noé : un test ouvert, sa seule question sautée, puis fermé.
  ('00000000-0000-4000-8000-0000000b0505', '00000000-0000-4000-8000-0000000b0c02', 'placement', 'ce2',
   '2026-12-01T10:00:00Z', '2026-12-01T10:20:00Z', '{}');

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b0501', '00000000-0000-4000-8000-0000000b0c01', '00000000-0000-4000-8000-0000000b0e01',
   0, 1, false, 0, '2026-12-01T10:00:00Z', '2026-12-01T10:05:00Z', 'answered'),
  ('00000000-0000-4000-8000-0000000b0503', '00000000-0000-4000-8000-0000000b0c01', '00000000-0000-4000-8000-0000000b0e01',
   0, 1, true, 0, '2026-12-03T10:00:00Z', '2026-12-03T10:05:00Z', 'answered'),
  ('00000000-0000-4000-8000-0000000b0504', '00000000-0000-4000-8000-0000000b0c01', '00000000-0000-4000-8000-0000000b0e01',
   0, 1, true, 0, '2026-12-04T10:00:00Z', '2026-12-04T10:05:00Z', 'answered'),
  ('00000000-0000-4000-8000-0000000b0505', '00000000-0000-4000-8000-0000000b0c02', '00000000-0000-4000-8000-0000000b0e01',
   0, 3, false, 0, '2026-12-01T10:00:00Z', null, 'skipped');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000b0a01","role":"authenticated","aal":"aal1"}',
  true
);

select is(
  (public.last_placement('00000000-0000-4000-8000-0000000b0c01') ->> 'ended_at')::timestamptz,
  '2026-12-01T10:20:00Z'::timestamptz,
  'Le test répondu se montre, malgré un test vide plus récent et la marque « abandonné »'
);

select is(
  public.last_placement('00000000-0000-4000-8000-0000000b0c01') -> 'result',
  '{"abandoned":true}'::jsonb,
  'Son résultat voyage avec sa date'
);

select is(
  public.last_placement('00000000-0000-4000-8000-0000000b0c02'),
  null::jsonb,
  'Un test clos sans aucune réponse n''est pas un test passé'
);

select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000b0a02","role":"authenticated","aal":"aal1"}',
  true
);

select throws_ok(
  $$select public.last_placement('00000000-0000-4000-8000-0000000b0c01')$$,
  'OL010',
  null,
  'Une autre famille ne lit pas ce test'
);

reset role;
update public.attempt_sessions
   set result = '{"suggested_level":"cm1"}'
 where id = '00000000-0000-4000-8000-0000000b0502';
set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000b0a01","role":"authenticated","aal":"aal1"}',
  true
);

select is(
  public.last_placement('00000000-0000-4000-8000-0000000b0c01') #>> '{result,suggested_level}',
  'cm1',
  'Un niveau suggéré se montre toujours, comme avant'
);

select ok(
  not has_function_privilege('anon', 'public.last_placement(uuid)', 'execute'),
  'Un visiteur sans compte ne peut pas l''appeler'
);

select ok(
  has_function_privilege('authenticated', 'public.last_placement(uuid)', 'execute'),
  'Un parent connecté le peut'
);

select * from finish();
rollback;
