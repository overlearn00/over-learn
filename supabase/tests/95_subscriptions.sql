-- Phase 2c : abonnement et droit d'accès.
--
-- Ce que ces tests cherchent à casser : s'offrir un abonnement par l'API,
-- continuer à travailler sans payer, et lire l'abonnement d'un autre.
begin;
create extension if not exists pgtap with schema extensions;

select plan(17);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000004a001',
   'authenticated', 'authenticated', 'phase2c.neuf@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000004a002',
   'authenticated', 'authenticated', 'phase2c.ancien@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Le second compte est VIEUX : son essai gratuit est écoulé.
update public.parents
   set created_at = now() - interval '60 days'
 where id = '00000000-0000-4000-8000-00000004a002';

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000004c001', '00000000-0000-4000-8000-00000004a001', 'Fanta', 'ce2'),
  ('00000000-0000-4000-8000-00000004c002', '00000000-0000-4000-8000-00000004a002', 'Omar', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-00000004e001', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published');

-- ================================================== l'essai gratuit
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  true,
  'Un compte tout neuf a accès : l''essai gratuit court depuis sa création'
);

-- La fonction de fond n'est plus exécutable par un client : il n'a aucune
-- raison de demander l'état d'accès d'un identifiant qu'il aurait deviné.
select throws_ok(
  $$select public.has_active_access('00000000-0000-4000-8000-00000004a001')$$,
  '42501',
  null,
  'has_active_access est interne : les clients passent par access_state, qui vérifie l''appelant'
);

select is(
  (public.access_state() ->> 'status'),
  'none',
  'Et il n''a pourtant aucun abonnement : l''essai n''en est pas un'
);

select isnt(
  (public.access_state() ->> 'trial_ends_at'),
  null,
  'La fin de l''essai est annoncée, pour être affichée sans la recalculer'
);

-- Le compte dont l'essai est écoulé n'a plus accès.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  false,
  'Soixante jours plus tard, sans abonnement, l''accès est fermé'
);

select throws_ok(
  $$select public.start_attempt_session('00000000-0000-4000-8000-00000004c002', 'practice')$$,
  'OL020',
  null,
  'Et la série est refusée par la BASE, pas seulement par l''écran : l''API REST est publique'
);

-- ================================================== l'abonnement
set local role postgres;
insert into public.subscriptions (parent_id, status, child_count, current_period_end)
values ('00000000-0000-4000-8000-00000004a002', 'active', 2, now() + interval '20 days');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  true,
  'Un abonnement actif rouvre l''accès'
);

select lives_ok(
  $$select public.start_attempt_session('00000000-0000-4000-8000-00000004c002', 'practice')$$,
  'Et la série repart'
);

-- Résilié, mais la période payée court encore.
set local role postgres;
update public.subscriptions
   set status = 'canceled', current_period_end = now() + interval '10 days',
       paid_until = now() + interval '10 days'
 where parent_id = '00000000-0000-4000-8000-00000004a002';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  true,
  'Résilié mais encore dans la période payée : l''accès reste ouvert — couper un service déjà payé serait du vol'
);

-- Période terminée.
set local role postgres;
update public.subscriptions
   set current_period_end = now() - interval '1 day',
       paid_until = now() - interval '1 day'
 where parent_id = '00000000-0000-4000-8000-00000004a002';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  false,
  'Période écoulée : l''accès se ferme'
);

-- La progression, elle, reste lisible : c'est le comportement par défaut.
select is(
  (public.access_state() ->> 'expiry_behavior'),
  'read_only',
  'À l''expiration, la progression reste consultable : effacer ce qu''un enfant a construit serait une punition'
);

-- ============================================ ce qui est interdit
select throws_ok(
  $$insert into public.subscriptions (parent_id, status)
    values ('00000000-0000-4000-8000-00000004a001', 'active')$$,
  '42501',
  null,
  'Un parent ne s''offre pas un abonnement par l''API'
);

select throws_ok(
  $$update public.subscriptions set status = 'active'
     where parent_id = '00000000-0000-4000-8000-00000004a002'$$,
  '42501',
  null,
  'Ni ne réactive le sien'
);

select throws_ok(
  $$select public.access_state('00000000-0000-4000-8000-00000004a001')$$,
  'OL010',
  null,
  'On ne lit pas l''état d''accès d''un autre compte'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.subscriptions
    where parent_id = '00000000-0000-4000-8000-00000004a002'),
  0,
  'Un parent ne lit pas l''abonnement d''un autre'
);

-- ============================================ les réglages tiennent
set local role postgres;

select throws_ok(
  $$update public.app_settings set value = '365'
     where key = 'subscription_grace_days'$$,
  '23514',
  null,
  'Le délai laissé à un paiement en retard est borné'
);

-- L'essai se coupe par le réglage, et le compte neuf perd alors son accès :
-- c'est ce qui prouve qu'aucun « 7 » n'est écrit en dur.
update public.app_settings set value = '0' where key = 'subscription_trial_days';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000004a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (public.access_state() ->> 'has_access')::boolean,
  false,
  'Essai réglé à zéro : le compte neuf n''a plus accès — la durée vient bien de la base'
);

select * from finish();
rollback;
