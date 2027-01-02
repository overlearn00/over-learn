-- UNE SÉRIE VIT TANT QUE L'ENFANT TRAVAILLE, ET UNE RÉPONSE NE SE PERD PAS (audit, lot 2).
--
-- Ce que ces tests cherchent à casser : fermer une série pendant qu'on lit son texte ; la
-- garder ouverte parce qu'on lit autre chose ; dire « pas fait » à un enfant qui a tout
-- réglé ; noter deux fois une réussite ; refuser une réponse pour un temps impossible.
begin;
create extension if not exists pgtap with schema extensions;

select plan(23);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e3a01',
   'authenticated', 'authenticated', 'z3.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Un profil par cas : le plafond de la famille n'est pas l'objet du test.
update public.app_settings set value = '12' where key = 'max_children_per_account';

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000e3c01', '00000000-0000-4000-8000-0000000e3a01', 'Lecture', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c02', '00000000-0000-4000-8000-0000000e3a01', 'Parti', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c03', '00000000-0000-4000-8000-0000000e3a01', 'Autre', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c04', '00000000-0000-4000-8000-0000000e3a01', 'Fini', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c05', '00000000-0000-4000-8000-0000000e3a01', 'Encore', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c06', '00000000-0000-4000-8000-0000000e3a01', 'Saute', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c07', '00000000-0000-4000-8000-0000000e3a01', 'Double', 'ce1'),
  ('00000000-0000-4000-8000-0000000e3c08', '00000000-0000-4000-8000-0000000e3a01', 'Temps', 'ce1');

insert into public.texts (id, slug, title, body, level_code, subject_code, theme_slug, status) values
  ('00000000-0000-4000-8000-0000000e3f01', 'z3-lu', '{"fr":"Lu"}', '{"fr":"Un texte."}', 'ce1', 'francais', (select min(slug) from public.themes), 'published'),
  ('00000000-0000-4000-8000-0000000e3f02', 'z3-ailleurs', '{"fr":"Ailleurs"}', '{"fr":"Un autre."}', 'ce1', 'francais', (select min(slug) from public.themes), 'published');

insert into public.exercises (
  id, type, subject_code, level_code, text_id, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000e3e01', 'comprehension', 'francais', 'ce1', '00000000-0000-4000-8000-0000000e3f01',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}', 'a', 'published'),
  ('00000000-0000-4000-8000-0000000e3e02', 'reformulation', 'maths', 'ce1', null,
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}', 'a', 'published'),
  ('00000000-0000-4000-8000-0000000e3e03', 'reformulation', 'maths', 'ce1', null,
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}', 'a', 'published');

-- ==================================================== la lecture est du travail
-- Cinq séries ouvertes il y a une heure, dont aucune n'a de réponse.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, text_id, started_at) values
  -- 1 : une page du texte de la série, tournée il y a deux minutes.
  ('00000000-0000-4000-8000-0000000e3501', '00000000-0000-4000-8000-0000000e3c01', 'practice', 'francais', 'ce1', '00000000-0000-4000-8000-0000000e3f01', now() - interval '1 hour'),
  -- 2 : une page du texte, tournée il y a quarante minutes, puis plus rien.
  ('00000000-0000-4000-8000-0000000e3502', '00000000-0000-4000-8000-0000000e3c02', 'practice', 'francais', 'ce1', '00000000-0000-4000-8000-0000000e3f01', now() - interval '1 hour'),
  -- 3 : l'enfant a quitté sa série et lit un AUTRE texte.
  ('00000000-0000-4000-8000-0000000e3503', '00000000-0000-4000-8000-0000000e3c03', 'practice', 'francais', 'ce1', '00000000-0000-4000-8000-0000000e3f01', now() - interval '1 hour'),
  -- 4 : série par matière ; le texte lu est celui d'une de ses questions.
  ('00000000-0000-4000-8000-0000000e3504', '00000000-0000-4000-8000-0000000e3c01', 'practice', 'francais', 'ce1', null, now() - interval '1 hour'),
  -- 5 : même enfant, mais aucune question de cette série ne s'appuie sur ce texte.
  ('00000000-0000-4000-8000-0000000e3505', '00000000-0000-4000-8000-0000000e3c01', 'practice', 'maths', 'ce1', null, now() - interval '1 hour');

insert into public.reading_progress (
  child_id, resource_type, resource_id, pages_total, last_page, pages_seen, started_at, updated_at
) values
  ('00000000-0000-4000-8000-0000000e3c01', 'text', '00000000-0000-4000-8000-0000000e3f01', 5, 3, '{1,2,3}', now() - interval '50 minutes', now() - interval '2 minutes'),
  ('00000000-0000-4000-8000-0000000e3c02', 'text', '00000000-0000-4000-8000-0000000e3f01', 5, 2, '{1,2}', now() - interval '50 minutes', now() - interval '40 minutes'),
  ('00000000-0000-4000-8000-0000000e3c03', 'text', '00000000-0000-4000-8000-0000000e3f02', 5, 2, '{1,2}', now() - interval '5 minutes', now() - interval '2 minutes');

select public.close_abandoned_sessions();

create function pg_temp.is_open(p_id uuid) returns boolean language sql as
  $fn$ select ended_at is null from public.attempt_sessions where id = p_id $fn$;

select ok(pg_temp.is_open('00000000-0000-4000-8000-0000000e3501'), 'Une page du texte vient d''être tournée : la série reste ouverte');
select ok(pg_temp.is_open('00000000-0000-4000-8000-0000000e3504'), 'Même règle quand la série est ouverte par matière');
select ok(not pg_temp.is_open('00000000-0000-4000-8000-0000000e3502'), 'Plus de page depuis quarante minutes : la série se ferme');
select ok(not pg_temp.is_open('00000000-0000-4000-8000-0000000e3503'), 'Lire un autre texte ne retient pas la série quittée');
select ok(not pg_temp.is_open('00000000-0000-4000-8000-0000000e3505'), 'Ni une série dont aucune question ne s''appuie sur ce texte');

-- ============================================== tout est réglé, donc c'est fait
create function pg_temp.done(p_child uuid) returns boolean language sql as
  $fn$ select (public.daily_exercise(p_child) ->> 'done_today')::boolean $fn$;
create temporary table opened (name text primary key, id uuid) on commit drop;
grant all on opened to authenticated;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000e3a01","role":"authenticated","aal":"aal1"}',
  true
);

insert into opened values
  ('fini', public.start_attempt_session('00000000-0000-4000-8000-0000000e3c04', 'practice', 'maths')),
  ('saute', public.start_attempt_session('00000000-0000-4000-8000-0000000e3c06', 'practice', 'maths')),
  ('double', public.start_attempt_session('00000000-0000-4000-8000-0000000e3c07', 'practice', 'maths')),
  ('temps', public.start_attempt_session('00000000-0000-4000-8000-0000000e3c08', 'practice', 'maths'));

select public.record_attempt((select id from opened where name = 'fini'), '00000000-0000-4000-8000-0000000e3e02', 'a');
select ok(not pg_temp.done('00000000-0000-4000-8000-0000000e3c04'), 'Une question sur deux : ce n''est pas encore fait');

select public.record_attempt((select id from opened where name = 'fini'), '00000000-0000-4000-8000-0000000e3e03', 'b');
select ok(not pg_temp.done('00000000-0000-4000-8000-0000000e3c04'), 'Un essai raté, un essai restant : pas encore');

select public.record_attempt((select id from opened where name = 'fini'), '00000000-0000-4000-8000-0000000e3e03', 'b');
select ok(pg_temp.done('00000000-0000-4000-8000-0000000e3c04'), 'Toutes les questions réglées : c''est fait, sans toucher « Terminer »');

select is(
  public.practice_session_view((select id from opened where name = 'fini')) ->> 'ended', 'false',
  'La série reste ouverte : l''écran de la dernière réponse ne change pas'
);

-- Tout sauter n'est pas travailler.
select public.record_attempt((select id from opened where name = 'saute'), id, null, 0, 0, null, 'skipped')
  from unnest(array['00000000-0000-4000-8000-0000000e3e02', '00000000-0000-4000-8000-0000000e3e03']::uuid[]) as id;
select ok(not pg_temp.done('00000000-0000-4000-8000-0000000e3c06'), 'Toutes les questions sautées, aucune réponse : ce n''est pas fait');

-- ======================================= une question réussie ne se renote pas
create temporary table answers on commit drop as
  select public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e02', 'b') as first;
select public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e03', 'a', 0, 1, 4000) as right_answer
  \gset
select is(
  public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e03', 'a', 0, 0, 9000),
  :'right_answer'::jsonb,
  'Renvoyer une réussite rend le même résultat'
);
select is(
  public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e03', 'b'),
  :'right_answer'::jsonb,
  'Même avec un mauvais choix : la réussite est acquise'
);
select is(
  public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e02', 'a') ->> 'attempt_no', '2',
  'Une question ratée garde son second essai'
);

reset role;
select is(
  (select array_agg(is_correct::text || '/' || hints_used || '/' || client_elapsed_ms)
     from public.attempts
    where session_id = (select id from opened where name = 'double') and exercise_id = '00000000-0000-4000-8000-0000000e3e03'),
  array['true/1/4000'],
  'Une seule ligne, celle de la réussite'
);
update public.exercises set status = 'draft' where id = '00000000-0000-4000-8000-0000000e3e03';
set local role authenticated;
select is(
  public.record_attempt((select id from opened where name = 'double'), '00000000-0000-4000-8000-0000000e3e03', 'a'),
  :'right_answer'::jsonb,
  'Et la question retirée entre-temps n''efface pas la réussite'
);
reset role;
select set_config('request.jwt.claims', '', true);
update public.exercises set status = 'published' where id = '00000000-0000-4000-8000-0000000e3e03';
set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000e3a01","role":"authenticated","aal":"aal1"}',
  true
);

-- ======================================== un temps impossible ne coûte rien
select lives_ok(
  format('select public.record_attempt(%L, %L, %L, 0, 0, 86400001)',
         (select id from opened where name = 'temps'), '00000000-0000-4000-8000-0000000e3e02', 'b'),
  'Plus de 24 heures : la réponse passe'
);
select lives_ok(
  format('select public.record_attempt(%L, %L, %L, 0, 0, -5)',
         (select id from opened where name = 'temps'), '00000000-0000-4000-8000-0000000e3e02', 'a'),
  'Un temps négatif : la réponse passe'
);
select lives_ok(
  format('select public.record_attempt(%L, %L, %L, 0, 0, 1800000000000)',
         (select id from opened where name = 'temps'), '00000000-0000-4000-8000-0000000e3e03', 'b'),
  'Une horloge partie de 1970 : la réponse passe aussi'
);
select lives_ok(
  format('select public.record_attempt(%L, %L, %L, 0, 0, 86400000)',
         (select id from opened where name = 'temps'), '00000000-0000-4000-8000-0000000e3e03', 'a'),
  'Tout juste 24 heures : accepté tel quel'
);
reset role;
select is(
  (select array_agg(client_elapsed_ms order by exercise_id, attempt_no)
     from public.attempts where session_id = (select id from opened where name = 'temps')),
  array[null, null, null, 86400000],
  'Le temps impossible est inconnu, pas inventé : il ne gonfle pas les minutes du parent'
);
select is(
  (select count(*)::integer from pg_proc as p join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'record_attempt'),
  1,
  'Une seule `record_attempt` : deux versions rendraient l''appel ambigu'
);
select ok(
  not has_function_privilege('anon', p.oid, 'execute')
    and has_function_privilege('authenticated', p.oid, 'execute'),
  'Et ses droits n''ont pas bougé'
)
from pg_proc as p where p.proname = 'record_attempt' and p.pronamespace = 'public'::regnamespace;
select throws_ok(
  $$set local role authenticated; select * from public.session_questions('00000000-0000-4000-8000-0000000e3501')$$,
  '42501', null,
  'L''état brut d''une série n''est pas un chemin de lecture pour un client'
);

select * from finish();
rollback;
