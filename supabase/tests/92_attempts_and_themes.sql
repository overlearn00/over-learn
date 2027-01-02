-- Phase 2a : thèmes, sessions et tentatives.
--
-- Chaque règle est testée en TENTANT de la contourner. Une règle qui ne tient
-- que dans un formulaire ne protège que le navigateur : l'API REST de Supabase
-- est publique, et c'est par là qu'on entre.
--
-- Les réglages sont testés EN LES CHANGEANT. Vérifier le défaut ne prouve rien
-- contre une valeur écrite en dur : il faut montrer qu'une autre valeur est
-- suivie.
begin;
create extension if not exists pgtap with schema extensions;

select plan(30);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000002a001',
   'authenticated', 'authenticated', 'phase2.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000002a002',
   'authenticated', 'authenticated', 'phase2.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000002c001', '00000000-0000-4000-8000-00000002a001', 'Lina', 'ce2'),
  ('00000000-0000-4000-8000-00000002c002', '00000000-0000-4000-8000-00000002a002', 'Noé', 'ce2');

-- Un exercice publié et un brouillon, pour vérifier qu'on ne répond pas à
-- n'importe quoi.
insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-00000002e001', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Reformule la phrase.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que la bonne réponse est a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-00000002e002', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Brouillon.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Invisible."}}',
   'a', 'draft');

-- Une question par exercice : il en faut plusieurs pour en jouer plusieurs.
insert into public.exercises (id, type, subject_code, level_code, content, correct_choice_id, status)
select v.id::uuid, e.type, e.subject_code, e.level_code, e.content, e.correct_choice_id, e.status
  from public.exercises as e,
       (values ('00000000-0000-4000-8000-00000002e003'), ('00000000-0000-4000-8000-00000002e004')) as v(id)
 where e.id = '00000000-0000-4000-8000-00000002e001';

-- ====================================================== thèmes
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select ok(
  (select count(*) from public.themes) >= 8,
  'Un parent connecté lit les thèmes publiés : ils servent à ranger les textes'
);

set local role postgres;
select set_config('request.jwt.claims', '', true);
insert into public.themes (slug, label, status, is_active)
values ('theme-en-preparation', '{"fr":"En préparation"}', 'draft', true),
       ('theme-retire', '{"fr":"Retiré"}', 'published', false);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select is(
  (select count(*)::int from public.themes where slug = 'theme-en-preparation'),
  0,
  'Un thème en brouillon n''apparaît pas côté client'
);

select is(
  (select count(*)::int from public.themes where slug = 'theme-retire'),
  0,
  'Un thème désactivé n''apparaît plus, même publié'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$insert into public.themes (slug, label) values ('nouveau-par-un-parent', '{"fr":"Pirate"}')$$,
  '42501',
  null,
  'Un parent ne crée pas de thème : le référentiel appartient à l''équipe éditoriale'
);

-- ================================================ sessions et tentatives
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- --- La filiation est vérifiée ------------------------------------------
select throws_ok(
  $$select public.start_attempt_session('00000000-0000-4000-8000-00000002c002', 'practice')$$,
  'OL010',
  null,
  'Un parent n''ouvre pas de session sur l''enfant d''une autre famille'
);

select lives_ok(
  $$select public.start_attempt_session('00000000-0000-4000-8000-00000002c001', 'practice', 'francais', 'ce2')$$,
  'Un parent ouvre une session pour son propre enfant'
);

-- --- Aucune écriture directe, même authentifiée -------------------------
select throws_ok(
  $$insert into public.attempts (session_id, child_id, exercise_id, attempt_no, is_correct, started_at)
    select id, child_id, '00000000-0000-4000-8000-00000002e001', 1, true, now()
      from public.attempt_sessions limit 1$$,
  '42501',
  null,
  'Un client ne peut pas écrire une tentative directement : il s''accorderait les bonnes réponses'
);

select throws_ok(
  $$insert into public.attempt_sessions (child_id, kind, started_at)
    values ('00000000-0000-4000-8000-00000002c001', 'practice', now())$$,
  '42501',
  null,
  'Un client ne peut pas créer une session directement'
);

-- --- La justesse est tranchée par la base -------------------------------
select is(
  (select (public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e001',
      'a') ->> 'is_correct')::boolean),
  true,
  'La bonne réponse est reconnue juste'
);

select is(
  (select (public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e003',
      'b') ->> 'is_correct')::boolean),
  false,
  'La mauvaise réponse est reconnue fausse'
);

select throws_ok(
  $$select public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e002',
      'a')$$,
  'OL012',
  null,
  'On ne répond pas à un exercice en brouillon, même en devinant son identifiant'
);

-- --- Le nombre d'essais suit le RÉGLAGE, pas une constante --------------
-- Deux essais par défaut : le troisième est refusé. Les deux sont RATÉS : une question
-- réussie ne se rejoue pas, elle rend son résultat (éprouvé dans Z3).
select is(
  (select (public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e004',
      'b') ->> 'attempt_no')::int),
  1,
  'Une nouvelle question repart au premier essai'
);

select is(
  (select (public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e004',
      'b') ->> 'tries_left')::int),
  0,
  'Au deuxième essai, il ne reste plus rien'
);

select throws_ok(
  $$select public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e004',
      'a')$$,
  'OL013',
  null,
  'Le troisième essai est refusé avec le réglage par défaut'
);

-- Le même scénario avec TROIS essais autorisés doit passer. C'est ce test-là
-- qui prouve qu'aucun 2 n'est écrit en dur.
set local role postgres;
update public.app_settings set value = '3' where key = 'attempts_max_tries_per_item';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select (public.record_attempt(
      (select id from public.attempt_sessions where child_id = '00000000-0000-4000-8000-00000002c001' limit 1),
      '00000000-0000-4000-8000-00000002e004',
      'a') ->> 'attempt_no')::int),
  3,
  'Avec le réglage à 3, le troisième essai passe : la limite vient bien de la base'
);

set local role postgres;
update public.app_settings set value = '2' where key = 'attempts_max_tries_per_item';

-- --- Les bornes des réglages --------------------------------------------
select throws_ok(
  $$update public.app_settings set value = '0' where key = 'attempts_max_tries_per_item'$$,
  '23514',
  null,
  'Zéro essai rendrait l''exercice injouable : refusé'
);

select throws_ok(
  $$update public.app_settings set value = '"surveillance"' where key = 'attempts_parent_visibility'$$,
  '23514',
  null,
  'Une visibilité inconnue est refusée'
);

select throws_ok(
  $$insert into public.app_settings (key, value) values ('reglage_invente', '1')$$,
  '23514',
  null,
  'Une clé inconnue reste refusée : une règle métier doit être écrite quelque part'
);

-- --- Le détail des réponses est fermé par défaut -------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.attempts),
  0,
  'Par défaut le parent ne lit AUCUNE tentative détaillée : le suivi n''est pas une surveillance'
);

select ok(
  (select (public.child_progress('00000000-0000-4000-8000-00000002c001') ->> 'answered')::int) > 0,
  'Mais l''agrégat, lui, répond : progression et notions à revoir restent visibles'
);

set local role postgres;
update public.app_settings set value = '"detail"' where key = 'attempts_parent_visibility';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  (select count(*) from public.attempts) > 0,
  'Avec le réglage sur "detail", le parent lit les réponses : la règle vient de la base'
);

-- L'autre famille reste invisible, quel que soit le réglage.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.attempts),
  0,
  'Le détail ouvert ne traverse pas les familles'
);

select throws_ok(
  $$select public.child_progress('00000000-0000-4000-8000-00000002c001')$$,
  'OL010',
  null,
  'La progression d''un enfant n''est pas lisible par une autre famille'
);

set local role postgres;
update public.app_settings set value = '"aggregate"' where key = 'attempts_parent_visibility';

-- --- Entretien : ni l'abandon ni la purge n'appartiennent aux clients ----
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000002a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.purge_attempt_details()$$,
  '42501',
  null,
  'Un client ne déclenche pas la purge des réponses'
);

select throws_ok(
  $$select public.close_abandoned_sessions()$$,
  '42501',
  null,
  'Un client ne clôt pas les séries abandonnées'
);

-- --- La purge efface le détail, garde la trace --------------------------
set local role postgres;
update public.attempts set answered_at = now() - interval '18 months',
                           started_at = now() - interval '18 months';

select ok(
  public.purge_attempt_details() > 0,
  'La purge agit sur les réponses plus vieilles que le réglage'
);

select is(
  (select count(*)::int from public.attempts where answer is not null),
  0,
  'Après purge, aucune réponse brute ne subsiste'
);

select ok(
  (select count(*) from public.attempts) > 0,
  'Mais les tentatives restent : la progression de l''enfant n''est pas effacée'
);

-- --- La suppression du compte emporte les tentatives --------------------
select is(
  (select count(*)::int
     from public.attempts
    where child_id = '00000000-0000-4000-8000-00000002c001'
      and not exists (select 1 from public.children where id = attempts.child_id)),
  0,
  'Préalable : les tentatives pointent sur un enfant existant'
);

delete from public.children where id = '00000000-0000-4000-8000-00000002c001';

select is(
  (select count(*)::int from public.attempts where child_id = '00000000-0000-4000-8000-00000002c001'),
  0,
  'Supprimer un profil enfant efface ses tentatives : rien ne survit au profil'
);

select * from finish();
rollback;
