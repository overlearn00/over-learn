-- ON NE SUPPRIME QUE CE QUI N'A SERVI À PERSONNE.
--
-- Recette manuelle du 11 novembre 2026, n° 18 et n° 5. Rien ne se supprimait,
-- jamais : un brouillon créé par erreur restait là, et la seule issue était
-- d'archiver. La règle posée ici est étroite, et ces tests vérifient qu'elle
-- le reste.
--
-- Ce que ces tests cherchent à casser :
--   * supprimer un contenu publié ;
--   * supprimer un brouillon qui A ÉTÉ publié puis dépublié — le statut
--     actuel ne dit rien du passé, et des enfants l'ont lu ;
--   * supprimer un exercice auquel un enfant a répondu ;
--   * supprimer une formule déjà rattachée à un tarif Stripe ;
--   * changer le type d'un exercice qui a déjà servi.
begin;
create extension if not exists pgtap with schema extensions;

select plan(10);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b7a01',
   'authenticated', 'authenticated', 'suppr.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b7a02',
   'authenticated', 'authenticated', 'suppr.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000b7a01', 'editor');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b7c01', '00000000-0000-4000-8000-0000000b7a02', 'Sami', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  -- Jamais publié, jamais tenté : supprimable.
  ('00000000-0000-4000-8000-0000000b7e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Brouillon.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft'),
  -- Publié : pas supprimable.
  ('00000000-0000-4000-8000-0000000b7e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Publie.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  -- Brouillon AUJOURD'HUI, mais publié hier : des enfants l'ont lu.
  ('00000000-0000-4000-8000-0000000b7e03', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Depublie.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft'),
  -- Brouillon jamais publié, mais déjà répondu (cas limite : un enfant a pu
  -- répondre avant la dépublication, et la tentative reste).
  ('00000000-0000-4000-8000-0000000b7e04', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Repondu.","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que a."}}',
   'a', 'draft');

-- La trace de publication du troisième. C'est elle, et non le statut, qui
-- interdit la suppression.
insert into public.admin_audit_log (actor_id, action, entity_type, entity_id, details) values
  ('00000000-0000-4000-8000-0000000b7a01', 'status_changed', 'exercise',
   '00000000-0000-4000-8000-0000000b7e03',
   '{"from": "draft", "to": "published", "title": "Depublie."}'::jsonb);

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000b7501', '00000000-0000-4000-8000-0000000b7c01',
   'practice', 'francais', 'ce2', now());

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
) values
  ('00000000-0000-4000-8000-0000000b7501', '00000000-0000-4000-8000-0000000b7c01',
   '00000000-0000-4000-8000-0000000b7e04', 0, 1, true, 0, now(), now(), 'answered');

insert into public.plans (id, code, name, amount_cents, stripe_price_id) values
  ('00000000-0000-4000-8000-0000000b7f01', 'essai-jetable', '{"fr":"Essai jetable"}', 500, null),
  ('00000000-0000-4000-8000-0000000b7f02', 'deja-vendue', '{"fr":"Deja vendue"}', 500, 'price_123');

-- ------------------------------------------- l'éditeur, second facteur franchi
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b7a01',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

select is(
  public.content_delete_check('exercise', '00000000-0000-4000-8000-0000000b7e01'),
  null,
  'Un brouillon jamais publié et jamais tenté est supprimable'
);

select is(
  public.content_delete_check('exercise', '00000000-0000-4000-8000-0000000b7e02'),
  'il n''est pas en brouillon',
  'Un exercice publié ne se supprime pas'
);

-- LE CAS QUI COMPTE : le statut actuel ne dit rien du passé.
select is(
  public.content_delete_check('exercise', '00000000-0000-4000-8000-0000000b7e03'),
  'il a déjà été publié',
  'Un brouillon qui a été publié autrefois ne se supprime pas non plus'
);

select is(
  public.content_delete_check('exercise', '00000000-0000-4000-8000-0000000b7e04'),
  'des élèves y ont déjà répondu',
  'Un exercice auquel un enfant a répondu ne se supprime pas'
);

select is(
  public.content_delete_check('plan', '00000000-0000-4000-8000-0000000b7f01'),
  null,
  'Une formule sans tarif Stripe est supprimable'
);

select is(
  public.content_delete_check('plan', '00000000-0000-4000-8000-0000000b7f02'),
  'un tarif Stripe y est rattaché',
  'Une formule déjà vendue ne se supprime pas'
);

-- --- La suppression elle-même --------------------------------------------
select lives_ok(
  $$select public.delete_content('exercise', '00000000-0000-4000-8000-0000000b7e01')$$,
  'Le brouillon vierge part'
);

select throws_ok(
  $$select public.delete_content('exercise', '00000000-0000-4000-8000-0000000b7e03')$$,
  'OL065',
  null,
  'La fonction relit la garde : un formulaire forgé ne passe pas (OL065)'
);

-- Le journal garde le titre, lu AVANT l'effacement : après, il n'y aurait
-- plus rien à lire (recette, n° 10).
reset role;
select is(
  (select details ->> 'title' from public.admin_audit_log
    where action = 'content_deleted'
      and entity_id = '00000000-0000-4000-8000-0000000b7e01'),
  'Brouillon.',
  'Le journal garde une photo du titre supprimé'
);

-- --- Le type d'un exercice ------------------------------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b7a01',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

select is(
  public.exercise_is_untouched('00000000-0000-4000-8000-0000000b7e04'),
  false,
  'Le type d''un exercice déjà répondu ne se change plus'
);

select * from finish();
rollback;
