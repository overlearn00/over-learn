-- UN BADGE COMPTE DES QUESTIONS, PAS DES ESSAIS (ADR 0101).
--
-- Ce que ces tests cherchent à casser : gagner dix fois la même question, perdre
-- « Français solide » pour avoir eu besoin d'un second essai, gagner « Sans filet » sur des
-- réponses déjà montrées, et voir retirer un badge déjà gagné.
--
-- Tout passe par `record_attempt`, comme un vrai enfant.
begin;
create extension if not exists pgtap with schema extensions;

select plan(13);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e2a01',
   'authenticated', 'authenticated', 'z2.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Un profil par cas : le plafond de la famille n'est pas l'objet du test.
update public.app_settings set value = '12' where key = 'max_children_per_account';

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000e2c01', '00000000-0000-4000-8000-0000000e2a01', 'Refait', 'ce2'),
  ('00000000-0000-4000-8000-0000000e2c02', '00000000-0000-4000-8000-0000000e2a01', 'Deux', 'ce2'),
  ('00000000-0000-4000-8000-0000000e2c03', '00000000-0000-4000-8000-0000000e2a01', 'Revele', 'ce2'),
  ('00000000-0000-4000-8000-0000000e2c04', '00000000-0000-4000-8000-0000000e2a01', 'Garde', 'ce2'),
  ('00000000-0000-4000-8000-0000000e2c05', '00000000-0000-4000-8000-0000000e2a01', 'Aide', 'ce2'),
  ('00000000-0000-4000-8000-0000000e2c06', '00000000-0000-4000-8000-0000000e2a01', 'Faible', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000e2e01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e02', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e03', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e04', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e05', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e06', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e07', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e08', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e09', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-0000000e2e10', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

-- Une série : `p_first` à `p_last`, la réponse juste précédée de `p_wrong` ratées.
create function pg_temp.play(
  p_child uuid, p_first integer, p_last integer, p_wrong integer default 0,
  p_right boolean default true, p_hints integer default 0
) returns void language plpgsql as $fn$
declare
  v_session uuid := public.start_attempt_session(p_child, 'practice', 'francais');
  v_exercise uuid;
begin
  for n in p_first..p_last loop
    v_exercise := ('00000000-0000-4000-8000-0000000e2e' || lpad(n::text, 2, '0'))::uuid;
    for i in 1..p_wrong loop
      perform public.record_attempt(v_session, v_exercise, 'b', 0, p_hints);
    end loop;
    if p_right then
      perform public.record_attempt(v_session, v_exercise, 'a', 0, p_hints);
    end if;
  end loop;
  perform public.end_attempt_session(v_session);
end;
$fn$;

create function pg_temp.badges(p_child uuid) returns text[] language sql as $fn$
  select coalesce(array_agg(badge_code order by badge_code), array[]::text[])
    from public.student_badges
   where child_id = p_child
     and badge_code in ('dix-bonnes-reponses', 'dix-sans-aide', 'francais-solide')
$fn$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-0000000e2a01","role":"authenticated","aal":"aal1"}',
  true
);

-- ------------------------------------------- une question refaite dix fois
select pg_temp.play('00000000-0000-4000-8000-0000000e2c01', 1, 1) from generate_series(1, 10);

select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c01'), array[]::text[],
  'La même question refaite dix fois ne donne aucun des trois badges'
);

select pg_temp.play('00000000-0000-4000-8000-0000000e2c01', 2, 9);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c01'), array[]::text[],
  'Neuf questions différentes : toujours aucun'
);

select pg_temp.play('00000000-0000-4000-8000-0000000e2c01', 10, 10);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c01'), array['dix-bonnes-reponses', 'dix-sans-aide', 'francais-solide'],
  'La dixième question différente donne les trois'
);

-- ------------------------------- dix réussies, dont trois au second essai
-- Les trois hésitations d'abord : en essais, l'enfant reste toujours sous 80 %.
select pg_temp.play('00000000-0000-4000-8000-0000000e2c02', 8, 10, 1);
select pg_temp.play('00000000-0000-4000-8000-0000000e2c02', 1, 7);

select ok(
  'francais-solide' = any (pg_temp.badges('00000000-0000-4000-8000-0000000e2c02')),
  'Dix questions réussies, dont trois au second essai : « Français solide »'
);

-- ------------------------- dix réponses montrées, puis refaites le lendemain
select pg_temp.play('00000000-0000-4000-8000-0000000e2c03', 1, 10, 2, false);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c03'), array[]::text[],
  'Dix questions ratées deux fois : aucun badge'
);

-- Le lendemain : la première série est repoussée d'un jour.
reset role;
update public.attempts
   set started_at = started_at - interval '1 day', answered_at = answered_at - interval '1 day'
 where child_id = '00000000-0000-4000-8000-0000000e2c03';
set local role authenticated;

select pg_temp.play('00000000-0000-4000-8000-0000000e2c03', 1, 10);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c03'), array['dix-bonnes-reponses', 'francais-solide'],
  'Refaites juste le lendemain : réussies, mais pas « Sans filet », la réponse avait été montrée'
);

-- ------------------------------------------------------- avec un indice
select pg_temp.play('00000000-0000-4000-8000-0000000e2c05', 1, 10, 0, true, 1);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c05'), array['dix-bonnes-reponses', 'francais-solide'],
  'Dix questions réussies avec un indice : pas « Sans filet »'
);

-- ------------------------------------------- sept réussies sur dix : trop peu
select pg_temp.play('00000000-0000-4000-8000-0000000e2c06', 1, 7);
select pg_temp.play('00000000-0000-4000-8000-0000000e2c06', 8, 10, 2, false);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c06'), array[]::text[],
  'Sept questions réussies sur dix : sous le seuil de 80 %'
);

-- Les badges et l'écran du parent racontent la même chose.
select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000e2c03') ->> 'solved')::integer, 10,
  'L''écran du parent compte les mêmes dix questions réussies'
);
select is(
  (public.child_metrics('00000000-0000-4000-8000-0000000e2c03') ->> 'solved_without_hints')::integer, 0,
  'Et n''en compte aucune sans aide'
);

-- ----------------------------------------------- un badge gagné reste gagné
reset role;
insert into public.student_badges (child_id, badge_code, awarded_at)
values ('00000000-0000-4000-8000-0000000e2c04', 'dix-bonnes-reponses', now());
set local role authenticated;
select pg_temp.play('00000000-0000-4000-8000-0000000e2c04', 1, 1);
select is(
  pg_temp.badges('00000000-0000-4000-8000-0000000e2c04'), array['dix-bonnes-reponses'],
  'Un badge gagné sous l''ancienne règle n''est pas retiré'
);

select throws_ok(
  $$select * from public.child_question_results('00000000-0000-4000-8000-0000000e2c01')$$,
  '42501', null,
  'La définition partagée n''est pas un chemin de lecture pour un client'
);

reset role;
select is(
  (select count(*)::integer from public.child_question_results('00000000-0000-4000-8000-0000000e2c03')), 10,
  'Elle rend une ligne par question, pas par essai'
);

select * from finish();
rollback;
