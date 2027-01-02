-- LA QUESTION RETIRÉE EST SAUTÉE PAR LA BASE, EN UN SEUL APPEL.
--
-- Déplacement S5 du relevé I0, lot 2 du brief « le SQL avant le Swift ». La
-- règle — « si Aïda dépublie un exercice pendant qu'un enfant est dessus, la
-- question est sautée et la série continue » — était un enchaînement écrit dans
-- `answerAction` : reconnaître OL012, puis rappeler `record_attempt` avec
-- `p_outcome = 'skipped'`. Trois clients, trois fois la même reconnaissance de
-- code à ne pas oublier.
--
-- Ce que ces tests cherchent à casser :
--   * faire du saut le comportement par défaut, ce qui ferait passer pour un
--     succès un appel qui devait être refusé (OL012) dans les tests de la
--     phase 2 ;
--   * laisser le drapeau accepter un identifiant d'exercice inventé ;
--   * laisser le drapeau contourner le plafond d'essais (OL013) ;
--   * laisser le drapeau noter un enfant, c'est-à-dire écrire une réponse, une
--     heure de réponse ou une justesse sur une question retirée ;
--   * laisser une question sautée entrer dans les chiffres de l'écran de fin ;
--   * laisser le drapeau changer quoi que ce soit sur un exercice PUBLIÉ.
begin;
create extension if not exists pgtap with schema extensions;

select plan(13);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c3a01',
   'authenticated', 'authenticated', 'skipflag.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c3c01', '00000000-0000-4000-8000-0000000c3a01', 'Issa', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  -- Celle qui reste publiée : le drapeau ne doit RIEN y changer.
  ('00000000-0000-4000-8000-0000000c3e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Reste publiee.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Celle qu'Aïda dépublie au milieu de la série.
  ('00000000-0000-4000-8000-0000000c3e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Depubliee en cours de route.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Celle qui servira à épuiser les essais, drapeau levé.
  ('00000000-0000-4000-8000-0000000c3e03', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Essais epuises.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000c3501', '00000000-0000-4000-8000-0000000c3c01',
   'practice', 'francais', 'ce2', now());

-- ------------------------------------------------- le parent, devant l'écran
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c3a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- ====================== 1. sur un exercice PUBLIÉ, le drapeau ne fait rien
-- La mauvaise réponse d'abord : une question réussie ne se rejoue pas.
select is(
  (public.record_attempt(
     '00000000-0000-4000-8000-0000000c3501',
     '00000000-0000-4000-8000-0000000c3e01',
     'b', 0, 0, null, 'answered', true
   ) ->> 'is_correct')::boolean,
  false,
  'Et la justesse est toujours tranchée par la base, pas par le drapeau'
);

select is(
  public.record_attempt(
    '00000000-0000-4000-8000-0000000c3501',
    '00000000-0000-4000-8000-0000000c3e01',
    'a', 0, 0, null, 'answered', true
  ) ->> 'outcome',
  'answered',
  'Drapeau levé, exercice publié : la réponse reste une réponse'
);

-- ------------------ Aïda dépublie la seconde, l'enfant est déjà dessus ----
reset role;
update public.exercises
   set status = 'draft'
 where id = '00000000-0000-4000-8000-0000000c3e02';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c3a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- ============ 2. DÉFAUT À `false` : OL012 exactement comme aujourd'hui
-- C'est la non-régression qui compte le plus : les tests 92, 93, 96 et B6
-- éprouvent un REFUS. Si le saut devenait le comportement par défaut, ils
-- resteraient verts en ayant cessé de vérifier quoi que ce soit.
select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000c3501',
      '00000000-0000-4000-8000-0000000c3e02',
      'a'
    )$$,
  'OL012',
  null,
  'Sans drapeau, un exercice dépublié est refusé (OL012), comme avant'
);

select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000c3501',
      '00000000-0000-4000-8000-0000000c3e02',
      'a', 0, 0, null, 'answered', false
    )$$,
  'OL012',
  null,
  'Drapeau explicitement à false : même refus, le défaut n''est pas un hasard'
);

-- ================= 3. DRAPEAU À `true` : la base saute, et elle le dit
select is(
  public.record_attempt(
    '00000000-0000-4000-8000-0000000c3501',
    '00000000-0000-4000-8000-0000000c3e02',
    'a', 0, 0, null, 'answered', true
  ) ->> 'outcome',
  'skipped',
  'Drapeau levé : l''exercice dépublié est SAUTÉ, sans erreur à rattraper'
);

-- Le client doit pouvoir distinguer « l'enfant a passé la question » de « la
-- question a disparu sous ses yeux » : les deux messages ne sont pas les mêmes.
select is(
  (public.record_attempt(
     public.start_attempt_session('00000000-0000-4000-8000-0000000c3c01', 'practice'),
     '00000000-0000-4000-8000-0000000c3e02',
     'a', 0, 0, null, 'answered', true
   ) ->> 'auto_skipped')::boolean,
  true,
  'Et le retour dit que c''est la base qui a tranché, pas l''enfant'
);

-- Un saut demandé par l'enfant n'est PAS un saut automatique.
select is(
  (public.record_attempt(
     '00000000-0000-4000-8000-0000000c3501',
     '00000000-0000-4000-8000-0000000c3e01',
     null, 0, 0, null, 'skipped', true
   ) ->> 'auto_skipped')::boolean,
  false,
  'Un saut demandé par l''enfant n''est pas annoncé comme automatique'
);

-- -------------- ce qui a VRAIMENT été écrit sur la question retirée -------
reset role;

select is(
  (select outcome::text from public.attempts
    where session_id = '00000000-0000-4000-8000-0000000c3501'
      and exercise_id = '00000000-0000-4000-8000-0000000c3e02'
      and item_index = 0),
  'skipped',
  'La ligne écrite est bien un saut, pas une réponse'
);

-- Le choix coché ne veut plus rien dire sur une question qui ne sera pas
-- notée : le laisser passer donnerait une fausse réponse à relire plus tard.
select is(
  (select answer from public.attempts
    where session_id = '00000000-0000-4000-8000-0000000c3501'
      and exercise_id = '00000000-0000-4000-8000-0000000c3e02'
      and item_index = 0),
  null,
  'Le choix coché n''est pas enregistré : une question sautée ne porte rien'
);

select is(
  (select bool_or(is_correct) from public.attempts
    where session_id = '00000000-0000-4000-8000-0000000c3501'
      and exercise_id = '00000000-0000-4000-8000-0000000c3e02'),
  false,
  'Et aucun saut n''est compté juste : on ne note personne sur une question retirée'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c3a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- ================ 4. LES CHIFFRES NE BOUGENT PAS
-- Une seule question a été répondue dans cette série (la publiée, deux essais).
-- Les sauts — demandé ou automatique — n'y entrent pas.
select is(
  (public.child_metrics(
     '00000000-0000-4000-8000-0000000c3c01',
     '00000000-0000-4000-8000-0000000c3501'
   ) ->> 'exercises_attempted')::integer,
  1,
  'Les questions sautées ne comptent dans aucun agrégat de l''écran de fin'
);

-- ================ 5. CE QUE LE DRAPEAU N'OUVRE PAS
-- Un exercice qui n'a jamais existé : le drapeau ne transforme pas un
-- identifiant inventé en question sautable.
select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000c3501',
      '00000000-0000-4000-8000-00000000dead',
      'a', 0, 0, null, 'answered', true
    )$$,
  'OL012',
  null,
  'Drapeau levé, exercice inexistant : toujours refusé (OL012)'
);

-- Le plafond d'essais reste un plafond : le drapeau ne regarde que la
-- publication. Sans cela, il suffirait de le lever pour répondre à l'infini.
select public.record_attempt(
  '00000000-0000-4000-8000-0000000c3501',
  '00000000-0000-4000-8000-0000000c3e03',
  'b', 0, 0, null, 'answered', true
);

select public.record_attempt(
  '00000000-0000-4000-8000-0000000c3501',
  '00000000-0000-4000-8000-0000000c3e03',
  'b', 0, 0, null, 'answered', true
);

select throws_ok(
  $$select public.record_attempt(
      '00000000-0000-4000-8000-0000000c3501',
      '00000000-0000-4000-8000-0000000c3e03',
      'b', 0, 0, null, 'answered', true
    )$$,
  'OL013',
  null,
  'Drapeau levé : le plafond d''essais refuse toujours le troisième (OL013)'
);

select * from finish();
rollback;
