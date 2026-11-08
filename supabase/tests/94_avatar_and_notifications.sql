-- Phase 2b : avatar, messages de l'avatar, notifications.
--
-- Les réglages sont éprouvés en les CHANGEANT : vérifier un défaut ne prouve
-- rien contre une valeur écrite en dur.
begin;
create extension if not exists pgtap with schema extensions;

select plan(20);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000003a001',
   'authenticated', 'authenticated', 'phase2b.avatarA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000003a002',
   'authenticated', 'authenticated', 'phase2b.avatarB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000003c001', '00000000-0000-4000-8000-00000003a001', 'Moussa', 'ce2'),
  ('00000000-0000-4000-8000-00000003c002', '00000000-0000-4000-8000-00000003a002', 'Inès', 'ce2');

-- ===================================================== avatar
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000003a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"skin":"teint-4","hair":"cheveux-courts"}')$$,
  'Les pièces libres sont acceptées'
);

select throws_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"skin":"cheveux-courts"}')$$,
  'OL016',
  null,
  'Une pièce rangée dans la mauvaise catégorie est refusée'
);

select throws_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"skin":"teint-arc-en-ciel"}')$$,
  'OL016',
  null,
  'Une pièce inconnue est refusée'
);

select throws_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"outfit":"tenue-cape"}')$$,
  'OL017',
  null,
  'Une pièce liée à un badge non gagné est refusée : un badge qu''on contourne ne vaut plus rien'
);

select throws_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c002',
      '{"skin":"teint-clair"}')$$,
  'OL010',
  null,
  'On ne change pas l''avatar de l''enfant d''une autre famille'
);

-- Le badge gagné ouvre la pièce.
-- La fenêtre calme est d'abord vidée : sans cela, le test réussirait ou
-- échouerait selon l'heure à laquelle on le lance.
set local role postgres;
update public.app_settings set value = '0' where key = 'notifications_quiet_hours_start';
update public.app_settings set value = '0' where key = 'notifications_quiet_hours_end';

insert into public.student_badges (child_id, badge_code, awarded_at)
values ('00000000-0000-4000-8000-00000003c001', 'trois-jours', now());

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000003a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"outfit":"tenue-cape"}')$$,
  'La même pièce est acceptée une fois le badge gagné'
);

-- Et le réglage « free » ouvre tout : la règle vient bien de la base.
set local role postgres;
update public.app_settings set value = '"free"' where key = 'avatar_unlock_mode';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000003a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-00000003c001',
      '{"accessory":"etoile"}')$$,
  'Avec avatar_unlock_mode à "free", une pièce non gagnée passe : le déblocage est un réglage'
);

set local role postgres;
update public.app_settings set value = '"badge"' where key = 'avatar_unlock_mode';

select throws_ok(
  $$update public.app_settings set value = '"cadeau"' where key = 'avatar_unlock_mode'$$,
  '23514',
  null,
  'Un mode de déblocage inconnu est refusé'
);

-- ============================================ messages de l'avatar
select is(
  (select count(*)::int from public.avatar_messages
    where child_id = '00000000-0000-4000-8000-00000003c001'
      and message_key = 'avatar.badge.earned'),
  1,
  'Un badge gagné fait parler l''avatar, une fois'
);

select is(
  (select count(*)::int
     from pg_catalog.pg_attribute
    where attrelid = 'public.avatar_messages'::regclass
      and attname in ('free_text', 'body', 'child_text')
      and not attisdropped),
  0,
  'Aucune colonne de texte libre : rien de ce qu''un enfant écrit n''est stocké, parce que rien n''est écrit'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000003a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$insert into public.avatar_messages (child_id, message_key, shown_at)
    values ('00000000-0000-4000-8000-00000003c001', 'coucou', now())$$,
  '42501',
  null,
  'Un client ne fait pas parler l''avatar : il écrirait n''importe quoi sur l''écran d''un enfant'
);

select throws_ok(
  $$select public.push_avatar_message('00000000-0000-4000-8000-00000003c001', 'coucou')$$,
  '42501',
  null,
  'Et il ne passe pas davantage par la fonction'
);

select throws_ok(
  $$select public.record_avatar_reply(
      (select id from public.avatar_messages
        where child_id = '00000000-0000-4000-8000-00000003c001' limit 1),
      'je-vais-mal')$$,
  'OL018',
  null,
  'La réponse de l''enfant est prise dans une liste fermée'
);

select lives_ok(
  $$select public.record_avatar_reply(
      (select id from public.avatar_messages
        where child_id = '00000000-0000-4000-8000-00000003c001' limit 1),
      'merci')$$,
  'Un choix de la liste est accepté'
);

-- ================================================== notifications
select is(
  (select count(*)::int from public.notifications
    where parent_id = '00000000-0000-4000-8000-00000003a001' and kind = 'badge'),
  1,
  'Le badge a prévenu le parent, dans son application'
);

-- Heures calmes couvrant l'heure courante du parent, dans SON fuseau : c'est
-- le fuseau de la famille qui décide, pas celui du serveur.
-- La fenêtre part de l'heure COURANTE et non de minuit. Avec un début figé à
-- 0 h, la fenêtre devenait [0 h, 0 h[ — donc vide — chaque fois que la CI
-- tournait à 23 h, et le test échouait une heure par jour.
set local role postgres;
update public.app_settings
   set value = to_jsonb(extract(hour from (now() at time zone 'Europe/Paris'))::integer)
 where key = 'notifications_quiet_hours_start';
update public.app_settings
   set value = to_jsonb(
         ((extract(hour from (now() at time zone 'Europe/Paris'))::integer + 1) % 24))
 where key = 'notifications_quiet_hours_end';

select is(
  (select public.notify_parent('00000000-0000-4000-8000-00000003a001', 'weekly-summary')),
  null,
  'Pendant les heures calmes, aucune notification n''est créée : rien ne justifie de réveiller une famille'
);

-- Fenêtre vide (début = fin) : les notifications repassent, et c'est le
-- plafond qui doit alors mordre. Le DÉBUT est remis à zéro lui aussi, sinon la
-- fenêtre resterait celle de l'heure courante et passerait minuit.
update public.app_settings set value = '0' where key = 'notifications_quiet_hours_start';
update public.app_settings set value = '0' where key = 'notifications_quiet_hours_end';
update public.app_settings set value = '1' where key = 'notifications_max_per_week';

select is(
  (select public.notify_parent('00000000-0000-4000-8000-00000003a001', 'weekly-summary')),
  null,
  'Au-delà du plafond hebdomadaire, plus rien n''est créé'
);

update public.app_settings set value = '5' where key = 'notifications_max_per_week';

select isnt(
  (select public.notify_parent('00000000-0000-4000-8000-00000003a001', 'weekly-summary')),
  null,
  'Plafond relevé, la notification repart : le plafond vient bien du réglage'
);

-- Cloisonnement.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000003a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.notifications
    where parent_id = '00000000-0000-4000-8000-00000003a001'),
  0,
  'Un parent ne lit pas la boîte d''un autre'
);

select throws_ok(
  $$select public.notify_parent('00000000-0000-4000-8000-00000003a002', 'badge')$$,
  '42501',
  null,
  'Un client ne crée pas ses propres notifications'
);

select * from finish();
rollback;
