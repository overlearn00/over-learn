-- LE MESSAGE DE L'AVATAR NE DATE PAS DE LA VEILLE.
--
-- `avatar_message_today` choisit ce que dit la bulle de l'accueil. Ces tests
-- cherchent à lui faire répéter « Bravo ! Tu viens de gagner un badge » le
-- lendemain, ou un message auquel l'enfant a déjà répondu, ou celui d'un autre
-- enfant.
--
-- Les messages sont posés DIRECTEMENT, en tant que `postgres`, pour écrire au
-- caractère près leur date d'affichage.
begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

-- ------------------------------------------------------------- fixtures
-- A : famille réelle à Paris. K : famille réelle à Kiritimati (UTC+14), où
-- « hier » et « aujourd'hui » ne tombent pas au même instant qu'à Paris.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b3a01',
   'authenticated', 'authenticated', 'b3.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b3a02',
   'authenticated', 'authenticated', 'b3.parentK@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

update public.parents set timezone = 'Pacific/Kiritimati'
 where id = '00000000-0000-4000-8000-0000000b3a02';

-- Ce décor a besoin de plus de profils que l'offre n'en inclut (deux). La
-- limite est un RÉGLAGE, et ces tests ne portent pas sur elle : on l'élargit
-- le temps du fichier. Le `rollback` final remet tout en place.
update public.app_settings set value = '12' where key = 'max_children_per_account';

insert into public.children (id, parent_id, first_name, level_code) values
  -- Message du jour.
  ('00000000-0000-4000-8000-0000000b3c01', '00000000-0000-4000-8000-0000000b3a01', 'Auj', 'ce2'),
  -- Message de la veille seulement.
  ('00000000-0000-4000-8000-0000000b3c02', '00000000-0000-4000-8000-0000000b3a01', 'Hier', 'ce2'),
  -- Message du jour, mais déjà répondu.
  ('00000000-0000-4000-8000-0000000b3c03', '00000000-0000-4000-8000-0000000b3a01', 'Repondu', 'ce2'),
  -- Kiritimati : un message une minute avant le minuit local.
  ('00000000-0000-4000-8000-0000000b3c04', '00000000-0000-4000-8000-0000000b3a02', 'Kiri', 'ce2');

insert into public.avatar_messages (child_id, message_key, params, shown_at, reply_choice, replied_at) values
  ('00000000-0000-4000-8000-0000000b3c01', 'avatar.badge.earned', '{}', now(), null, null),
  ('00000000-0000-4000-8000-0000000b3c02', 'avatar.badge.earned', '{}', now() - interval '1 day', null, null),
  ('00000000-0000-4000-8000-0000000b3c03', 'avatar.badge.earned', '{}', now(), 'merci', now()),
  ('00000000-0000-4000-8000-0000000b3c04', 'avatar.badge.earned', '{}',
   (date_trunc('day', now() at time zone 'Pacific/Kiritimati') - interval '1 minute')
     at time zone 'Pacific/Kiritimati',
   null, null);

-- ======================================================================
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b3a01', 'role', 'authenticated')::text,
  true
);

select is(
  public.avatar_message_today('00000000-0000-4000-8000-0000000b3c01') ->> 'key',
  'avatar.badge.earned',
  'Un badge gagné aujourd''hui : la bulle le dit'
);

select is(
  public.avatar_message_today('00000000-0000-4000-8000-0000000b3c02') ->> 'key',
  'avatar.message.neutral',
  'Un badge gagné HIER : la bulle ne dit plus « tu viens de gagner », elle porte le message neutre'
);

select is(
  public.avatar_message_today('00000000-0000-4000-8000-0000000b3c03') ->> 'key',
  'avatar.message.neutral',
  'Un message auquel l''enfant a déjà répondu ne revient pas'
);

select is(
  public.avatar_message_today('00000000-0000-4000-8000-0000000b3c03') -> 'params',
  '{}'::jsonb,
  'Le message neutre arrive avec des paramètres vides : l''écran n''a rien à deviner'
);

select throws_ok(
  $$select public.avatar_message_today('00000000-0000-4000-8000-0000000b3c04')$$,
  'OL010',
  null,
  'Le message de l''enfant d''une autre famille ne sort pas'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b3a02', 'role', 'authenticated')::text,
  true
);

select is(
  public.avatar_message_today('00000000-0000-4000-8000-0000000b3c04') ->> 'key',
  'avatar.message.neutral',
  'Une minute avant le minuit LOCAL de la famille, c''était hier : le jour est celui de la famille, pas celui du serveur'
);

select * from finish();
rollback;
