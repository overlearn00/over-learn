-- LE FUSEAU DE LA FAMILLE SUIT L'APPAREIL (ADR 0100).
--
-- Ce que ces tests cherchent à casser : écrire le fuseau d'un autre compte, écrire la
-- colonne sans passer par la fonction, perdre le bon fuseau pour un nom inconnu ou masqué,
-- et refuser l'entrée à une famille pour un fuseau illisible.
begin;
create extension if not exists pgtap with schema extensions;

select plan(24);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e1a01',
   'authenticated', 'authenticated', 'z1.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e1a02',
   'authenticated', 'authenticated', 'z1.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Un compte de test, dont l'horloge se décale : trois jours se jouent en trois lignes.
update public.parents set is_test_account = true where id = '00000000-0000-4000-8000-0000000e1a01';

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000e1c01', '00000000-0000-4000-8000-0000000e1a01', 'Maëlle', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000e1e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

-- Répondre à une heure LOCALE de Guadeloupe, `p_day` jours après aujourd'hui.
create function pg_temp.answer_at(p_day integer, p_time time) returns integer
language plpgsql as $fn$
begin
  insert into public.app_time_offsets (parent_id, offset_seconds)
  values ('00000000-0000-4000-8000-0000000e1a01',
          extract(epoch from (
            (((now() at time zone 'America/Guadeloupe')::date + p_day) + p_time)
              at time zone 'America/Guadeloupe') - now())::integer)
  on conflict (parent_id) do update set offset_seconds = excluded.offset_seconds;
  perform set_config('request.jwt.claims',
                     '{"sub":"00000000-0000-4000-8000-0000000e1a01","role":"authenticated","aal":"aal1"}', true);
  perform public.record_attempt(
    public.start_attempt_session('00000000-0000-4000-8000-0000000e1c01', 'practice'), '00000000-0000-4000-8000-0000000e1e01', 'a');
  return public.child_streak('00000000-0000-4000-8000-0000000e1c01');
end;
$fn$;

-- ================================================ ce que la fonction retient
set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000e1a01","role":"authenticated","aal":"aal1"}',
  true
);

select is(
  public.account_state() ->> 'timezone', 'Europe/Paris',
  'Préalable : un compte neuf est à l''heure de Paris'
);

select is(
  public.remember_device_timezone('America/Guadeloupe'), 'America/Guadeloupe',
  'Le fuseau de l''appareil est retenu, et rendu'
);

select is(
  public.account_state() ->> 'timezone', 'America/Guadeloupe',
  'Le compte le garde'
);

select is(
  public.remember_device_timezone(name), 'America/Guadeloupe',
  format('Ignoré sans erreur, et le bon fuseau reste : %s', coalesce(quote_literal(left(name, 12)), 'null'))
)
from unnest(array[
  null, '', 'Mars/Olympus', 'UTC', 'Etc/UTC', 'GMT', 'Etc/GMT+4', 'GMT+0200', 'Zulu',
  'Atlantic/Reykjavik',
  repeat('A/', 5000)
]) as name;

select is(
  public.remember_device_timezone('Asia/Calcutta'), 'Asia/Calcutta',
  'Un ancien nom, que des navigateurs rendent encore, est accepté'
);

select is(
  public.remember_device_timezone('America/Guadeloupe'), 'America/Guadeloupe',
  'Et le fuseau suit l''appareil quand il rentre'
);

select throws_ok(
  $$update public.parents set timezone = 'Asia/Tokyo' where id = '00000000-0000-4000-8000-0000000e1a01'$$,
  '42501', null,
  'La colonne ne s''écrit pas directement : la fonction est le seul chemin'
);

select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000e1a02","role":"authenticated","aal":"aal1"}',
  true
);

select is(
  public.account_state() ->> 'timezone', 'Europe/Paris',
  'Le compte voisin n''a pas bougé'
);

select set_config('request.jwt.claims', '', true);
select throws_ok(
  $$select public.remember_device_timezone('Asia/Tokyo')$$,
  '42501', null,
  'Sans compte, rien ne s''écrit'
);

reset role;
select ok(
  not has_function_privilege('anon', 'public.remember_device_timezone(text)', 'execute'),
  'Un visiteur ne peut pas l''appeler'
);

-- ================================ trois jours de suite, vus de Guadeloupe
-- 19 h 30 en Guadeloupe, c'est déjà le lendemain à Paris.
select is(pg_temp.answer_at(1, '10:00'), 1, 'Premier jour, 10 h : un jour');
select is(pg_temp.answer_at(2, '19:30'), 2, 'Deuxième jour, 19 h 30 : deux jours');
select is(pg_temp.answer_at(3, '10:00'), 3, 'Troisième jour, 10 h : trois jours');

select ok(
  exists (select 1 from public.student_badges
           where child_id = '00000000-0000-4000-8000-0000000e1c01' and badge_code = 'trois-jours'),
  'Et le badge des trois jours tombe'
);

select * from finish();
rollback;
