-- LE TYPE D'UN EXERCICE QUI A SERVI NE CHANGE PLUS, PAR AUCUN CHEMIN.
--
-- Audit de la PR 26, point 2. Le contrôle vivait dans `lib/admin.ts` : l'écran
-- ne PROPOSAIT pas le champ. Mais deux autres chemins écrivent `type` sans
-- jamais passer par cet écran :
--
--   * l'import « mettre à jour l'existant », qui réécrit la ligne entière ;
--   * `restore_content_revision`, qui remet le type de la photo.
--
-- Les deux pouvaient transformer une `reformulation` déjà répondue en
-- `comprehension`, et toutes les tentatives enregistrées devenaient
-- incomparables — en silence, puisque rien ne le disait.
--
-- Ce que ces tests cherchent à casser : les trois chemins, un par un.
begin;
create extension if not exists pgtap with schema extensions;

select plan(8);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c1a01',
   'authenticated', 'authenticated', 'type.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c1a02',
   'authenticated', 'authenticated', 'type.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000c1a01', 'editor');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c1c01', '00000000-0000-4000-8000-0000000c1a02', 'Elio', 'ce2');

insert into public.exercises (
  id, code, type, subject_code, level_code, content, correct_choice_id, status
) values
  -- Vierge : son type peut encore changer.
  ('00000000-0000-4000-8000-0000000c1e01', 'c1-vierge', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Vierge.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft'),
  -- Déjà répondu : son type est figé.
  ('00000000-0000-4000-8000-0000000c1e02', 'c1-repondu', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Repondu.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000c1501', '00000000-0000-4000-8000-0000000c1c01',
   'practice', 'francais', 'ce2', now());

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000c1501', '00000000-0000-4000-8000-0000000c1c01',
   '00000000-0000-4000-8000-0000000c1e02', 0, 1, true, 0, now(), now(), 'answered');

-- La photo d'une révision où le type était autre : c'est elle que la
-- restauration remettrait en place.
insert into public.content_revisions (entity_type, entity_id, revision, snapshot) values
  ('exercise', '00000000-0000-4000-8000-0000000c1e02', 1,
   '{"type": "positioning", "subject_code": "francais", "level_code": "ce2",
     "content": {"fr": {"prompt": "Repondu.", "choices": [{"id": "a", "label": "A"},
       {"id": "b", "label": "B"}], "explanation": "Parce que a."}},
     "correct_choice_id": "a", "schema_version": 1}'::jsonb);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c1a01',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

-- --- Chemin 1 : l'écriture directe, celle du formulaire -------------------
select lives_ok(
  $$update public.exercises set type = 'positioning'
     where id = '00000000-0000-4000-8000-0000000c1e01'$$,
  'Le type d''un brouillon vierge change encore'
);

select throws_ok(
  $$update public.exercises set type = 'comprehension'
     where id = '00000000-0000-4000-8000-0000000c1e02'$$,
  'OL066',
  null,
  'Le type d''un exercice déjà répondu est refusé par la base (OL066)'
);

-- Le reste de l'exercice reste modifiable : on fige le TYPE, pas la fiche.
select lives_ok(
  $$update public.exercises
       set content = jsonb_set(content, '{fr,explanation}', '"Une meilleure explication."')
     where id = '00000000-0000-4000-8000-0000000c1e02'$$,
  'Corriger l''explication d''un exercice déjà répondu reste possible'
);

-- --- Chemin 2 : l'import « mettre à jour l'existant » ---------------------
-- `positioning` et non `comprehension` : une compréhension sans texte serait
-- refusée pour une AUTRE raison, et le test ne prouverait rien.
--
-- La ligne est refusée À LA VALIDATION, pas à l'écriture : une exception
-- annulerait tout le fichier, et un import de deux cents lignes serait perdu
-- pour une seule. Le déclencheur reste derrière, pour les chemins qui ne
-- passent pas par la validation — la restauration, plus bas, le montre.
select is(
  (public.import_content('exercise', $json$[
     {"code":"c1-repondu","type":"positioning","subject_code":"francais",
      "level_code":"ce2","text_slug":"","prompt_fr":"Repondu.",
      "choice_1":"A","choice_2":"B","choice_3":"","choice_4":"","correct":"1",
      "explanation_fr":"Parce que a."}
   ]$json$::jsonb, true) ->> 'updated')::int,
  0,
  'L''import ne peut pas changer le type non plus, même en mise à jour'
);

select ok(
  (public.import_content('exercise', $json$[
     {"code":"c1-repondu","type":"positioning","subject_code":"francais",
      "level_code":"ce2","text_slug":"","prompt_fr":"Repondu.",
      "choice_1":"A","choice_2":"B","choice_3":"","choice_4":"","correct":"1",
      "explanation_fr":"Parce que a."}
   ]$json$::jsonb, true) #>> '{rejected,0,errors,0}') like '%le type de cet exercice ne peut plus changer%',
  'Et la ligne refusée dit pourquoi, avec son numéro'
);

-- Le MÊME import sans changer le type passe : c'est bien le type qu'on fige.
select is(
  (public.import_content('exercise', $json$[
     {"code":"c1-repondu","type":"reformulation","subject_code":"francais",
      "level_code":"ce2","text_slug":"","prompt_fr":"Consigne corrigee.",
      "choice_1":"A","choice_2":"B","choice_3":"","choice_4":"","correct":"1",
      "explanation_fr":"Parce que a."}
   ]$json$::jsonb, true) ->> 'updated')::int,
  1,
  'Le même import qui ne touche pas au type met bien à jour'
);

-- --- Chemin 3 : la restauration d'une révision ----------------------------
select throws_ok(
  $$select public.restore_content_revision(
      'exercise', '00000000-0000-4000-8000-0000000c1e02', 1
    )$$,
  'OL066',
  null,
  'Restaurer une version d''un autre type est refusé (OL066)'
);

-- L'exercice n'a pas bougé : le refus a bien annulé la restauration.
select is(
  (select type::text from public.exercises
    where id = '00000000-0000-4000-8000-0000000c1e02'),
  'reformulation',
  'Et l''exercice est resté ce qu''il était'
);

select * from finish();
rollback;
