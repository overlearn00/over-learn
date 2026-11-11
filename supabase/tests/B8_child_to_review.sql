-- « À REVOIR » NOMME CE QUI A RÉSISTÉ, ET NE COMPTE RIEN.
--
-- Recette manuelle du 11 novembre 2026, n° 13. Les trois chiffres de l'écran
-- de progrès comptent le MEILLEUR résultat par question : une erreur corrigée
-- disparaît, et c'est le bon choix pour un enfant. Ils ne peuvent donc jamais
-- montrer ce qui a coincé — ce que le site public promet pourtant au parent.
--
-- Ce que ces tests cherchent à casser :
--   * oublier une question trouvée seulement au second essai ;
--   * y faire figurer une question trouvée du premier coup ;
--   * blanchir une question en la refaisant juste PLUS TARD, après que sa
--     réponse a été révélée ;
--   * proposer de revoir un exercice qui n'est plus publié ;
--   * lire les questions d'un enfant d'une autre famille.
begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b8a01',
   'authenticated', 'authenticated', 'revoir.a@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b8a02',
   'authenticated', 'authenticated', 'revoir.b@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b8c01', '00000000-0000-4000-8000-0000000b8a01', 'Inès', 'ce2'),
  ('00000000-0000-4000-8000-0000000b8c02', '00000000-0000-4000-8000-0000000b8a02', 'Yann', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  -- Ratée puis trouvée : à revoir.
  ('00000000-0000-4000-8000-0000000b8e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Celle qui a resiste.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Trouvée du premier coup : pas à revoir.
  ('00000000-0000-4000-8000-0000000b8e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Celle qui est tombee seule.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Ratée, mais retirée depuis : on n'envoie personne dans une impasse.
  ('00000000-0000-4000-8000-0000000b8e03', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Celle qui a ete retiree.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b8501', '00000000-0000-4000-8000-0000000b8c01',
   'practice', 'francais', 'ce2', now() - interval '2 days'),
  -- Une série PLUS TARD, où la question est refaite juste.
  ('00000000-0000-4000-8000-0000000b8502', '00000000-0000-4000-8000-0000000b8c01',
   'practice', 'francais', 'ce2', now());

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  -- e01 : ratée puis trouvée, dans la PREMIÈRE série.
  ('00000000-0000-4000-8000-0000000b8501', '00000000-0000-4000-8000-0000000b8c01',
   '00000000-0000-4000-8000-0000000b8e01', 0, 1, false, 0,
   now() - interval '2 days', now() - interval '2 days', 'answered'),
  ('00000000-0000-4000-8000-0000000b8501', '00000000-0000-4000-8000-0000000b8c01',
   '00000000-0000-4000-8000-0000000b8e01', 0, 2, true, 0,
   now() - interval '2 days', now() - interval '2 days', 'answered'),
  -- e02 : trouvée du premier coup.
  ('00000000-0000-4000-8000-0000000b8501', '00000000-0000-4000-8000-0000000b8c01',
   '00000000-0000-4000-8000-0000000b8e02', 0, 1, true, 0,
   now() - interval '2 days', now() - interval '2 days', 'answered'),
  -- e03 : ratée, et l'exercice a été retiré depuis.
  ('00000000-0000-4000-8000-0000000b8501', '00000000-0000-4000-8000-0000000b8c01',
   '00000000-0000-4000-8000-0000000b8e03', 0, 1, false, 0,
   now() - interval '2 days', now() - interval '2 days', 'answered'),
  -- e01 refaite JUSTE deux jours plus tard : sa réponse avait été révélée, et
  -- cela ne doit rien blanchir.
  ('00000000-0000-4000-8000-0000000b8502', '00000000-0000-4000-8000-0000000b8c01',
   '00000000-0000-4000-8000-0000000b8e01', 0, 1, true, 0, now(), now(), 'answered');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b8a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

select is(
  jsonb_array_length(public.child_to_review('00000000-0000-4000-8000-0000000b8c01')),
  1,
  'Une seule question à revoir : celle qui a résisté et qui est encore publiée'
);

select is(
  public.child_to_review('00000000-0000-4000-8000-0000000b8c01') -> 0 ->> 'exercise_id',
  '00000000-0000-4000-8000-0000000b8e01',
  'C''est bien celle qui n''est pas tombée du premier coup'
);

select is(
  public.child_to_review('00000000-0000-4000-8000-0000000b8c01') -> 0 ->> 'prompt',
  'Celle qui a resiste.',
  'La consigne voyage avec, pour que l''écran la nomme sans requête de plus'
);

-- Les chiffres, eux, ne bougent pas : trois questions commencées, DEUX
-- trouvées (la troisième a été retirée avant d'être réussie). C'est voulu, et
-- c'est pour cela que la liste existe à côté.
select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b8c01') ->> 'solved')::integer,
  2,
  'Les chiffres existants sont inchangés : une erreur corrigée reste corrigée'
);

select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000b8c01') ->> 'solved_first_try')::integer,
  1,
  'Et « du premier coup » compte toujours une seule question'
);

-- L'enfant d'une autre famille reste hors de portée.
select throws_ok(
  $$select public.child_to_review('00000000-0000-4000-8000-0000000b8c02')$$,
  'OL010',
  null,
  'Les questions d''un enfant d''une autre famille sont refusées (OL010)'
);

select * from finish();
rollback;
