-- Modèle de contenu : ce que le schéma JSON refuse, et l'historique des
-- modifications. On tente chaque écriture invalide pour de vrai.
begin;
create extension if not exists pgtap with schema extensions;

select plan(11);

insert into public.subjects (code, label, is_active)
values ('matiere-schema', '{"fr":"Test schéma"}', false);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000e1',
   'authenticated', 'authenticated', 'editeur.schema@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000e2',
   'authenticated', 'authenticated', 'parent.schema@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000e1', 'editor');

-- --- Ce que le schéma accepte ---------------------------------------------
select lives_ok(
  $$insert into public.exercises
      (id, type, subject_code, level_code, content, correct_choice_id, status)
    values ('00000000-0000-4000-8000-0000000000c9', 'reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Question","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Parce que."},
              "en":{"prompt":"Question","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"Because."}}',
            'a', 'draft')$$,
  'Un contenu bien formé, en deux langues, est accepté'
);

-- --- Ce qu'il refuse -------------------------------------------------------
select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Sans explication","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}]}}',
            'a')$$,
  '23514', null,
  'Un exercice sans explication est refusé : le produit vérifie la compréhension'
);

select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Un seul choix","choices":[{"id":"a","label":"A"}],"explanation":"E"}}',
            'a')$$,
  '23514', null,
  'Un QCM à un seul choix est refusé'
);

select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Clé inconnue","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E","couleur":"rouge"}}',
            'a')$$,
  '23514', null,
  'Une clé non prévue par le schéma est refusée'
);

select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Choix différents","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"},
              "en":{"prompt":"Different choices","choices":[{"id":"x","label":"X"},{"id":"y","label":"Y"}],"explanation":"E"}}',
            'a')$$,
  '23514', null,
  'Des identifiants de choix différents d''une langue à l''autre sont refusés'
);

select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Bonne réponse absente","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
            'z')$$,
  '23514', null,
  'Une bonne réponse qui ne figure pas dans les choix est refusée'
);

select throws_ok(
  $$insert into public.exercises (type, subject_code, level_code, content, correct_choice_id, schema_version)
    values ('reformulation', 'matiere-schema', '4e',
            '{"fr":{"prompt":"Version inconnue","choices":[{"id":"a","label":"A"},{"id":"b","label":"B"}],"explanation":"E"}}',
            'a', 99)$$,
  '23514', null,
  'Une version de schéma inconnue est refusée'
);

-- --- Historique des modifications ------------------------------------------
select is(
  (select count(*)::int from public.content_revisions
    where entity_id = '00000000-0000-4000-8000-0000000000c9'),
  0,
  'Aucune révision avant la première modification'
);

update public.exercises
   set status = 'published'
 where id = '00000000-0000-4000-8000-0000000000c9';

select is(
  (select count(*)::int from public.content_revisions
    where entity_type = 'exercise' and entity_id = '00000000-0000-4000-8000-0000000000c9'),
  1,
  'Une modification laisse une révision'
);

select is(
  (select snapshot ->> 'status' from public.content_revisions
    where entity_id = '00000000-0000-4000-8000-0000000000c9' order by revision desc limit 1),
  'draft',
  'La révision garde l''état AVANT modification'
);

-- --- Qui peut lire l'historique -------------------------------------------
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000e2', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.content_revisions),
  0,
  'Un parent ne voit aucune révision de contenu'
);

select * from finish();
rollback;
