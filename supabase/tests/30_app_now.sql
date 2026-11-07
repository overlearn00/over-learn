-- Heure applicative : le décalage n'existe que sur un compte de test.
begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000a1', 'authenticated', 'authenticated', 'test.compte@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000b1', 'authenticated', 'authenticated', 'reel.compte@overlearn.test', '', now(), now());

update public.parents set is_test_account = true where id = '00000000-0000-4000-8000-0000000000a1';

-- Compte de test : décalage accepté.
insert into public.app_time_offsets (parent_id, offset_seconds)
values ('00000000-0000-4000-8000-0000000000a1', 172800);

-- app_now se lit désormais DU POINT DE VUE de l'appelant : le décalage
-- n'appartient qu'à son propriétaire (ou à un admin). Les tests doivent donc
-- se faire passer pour le parent concerné, comme le ferait l'application.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000a1', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  public.app_now('00000000-0000-4000-8000-0000000000a1') > now() + interval '47 hours',
  'app_now applique le décalage pour le propriétaire du compte de test'
);

select ok(
  public.app_now() between now() - interval '1 minute' and now() + interval '1 minute',
  'app_now sans parent rend l''heure réelle'
);

-- Le point que cette migration corrige : emprunter l'heure d'un autre compte.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000b1', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  public.app_now('00000000-0000-4000-8000-0000000000a1')
    between now() - interval '1 minute' and now() + interval '1 minute',
  'Un autre parent ne peut pas emprunter le décalage d''un compte de test'
);

select ok(
  public.app_now('00000000-0000-4000-8000-0000000000b1') between now() - interval '1 minute' and now() + interval '1 minute',
  'app_now rend l''heure réelle pour un compte normal'
);

-- Un administrateur peut reproduire ce que voit un compte de test.
-- La nomination se fait en tant que postgres : la RLS de staff_members
-- interdit (volontairement) à un parent de s'attribuer un rôle.
reset role;
insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000b1', 'admin');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000000b1', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  public.app_now('00000000-0000-4000-8000-0000000000a1') > now() + interval '47 hours',
  'Un administrateur voit bien l''heure décalée d''un compte de test'
);

reset role;

-- Compte réel : le trigger refuse le décalage, même en tant que postgres.
select throws_ok(
  $$insert into public.app_time_offsets (parent_id, offset_seconds)
    values ('00000000-0000-4000-8000-0000000000b1', 86400)$$,
  '23514',
  null,
  'Un décalage temporel est refusé sur un compte qui n''est pas de test'
);

-- Un décalage hors bornes est une erreur de saisie.
select throws_ok(
  $$update public.app_time_offsets set offset_seconds = 999999999
     where parent_id = '00000000-0000-4000-8000-0000000000a1'$$,
  '23514',
  null,
  'Un décalage supérieur à un an est refusé'
);

select * from finish();
rollback;
