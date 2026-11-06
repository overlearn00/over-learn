-- Privilèges d'exécution et protection du dernier administrateur.
--
-- Ce fichier existe parce que `revoke ... from public` avait laissé intacts les
-- grants explicites posés par les DEFAULT PRIVILEGES de Supabase : anon pouvait
-- appeler delete_account. Le test interdit que cela revienne.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

-- --- Aucune fonction exécutable par anon ni par PUBLIC ---------------------
-- Liste blanche volontairement VIDE : un visiteur non connecté n'a aucune
-- raison d'exécuter du code applicatif. L'ajouter ici devra être un choix.
select is(
  (select count(*)::int
     from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')),
  0,
  'Aucune fonction SECURITY DEFINER n''est exécutable par anon'
);

select is(
  (select count(*)::int
     from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')),
  0,
  'Aucune fonction de public n''est exécutable par anon, SECURITY DEFINER ou non'
);

select is(
  (select count(*)::int
     from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proacl::text like '%=X/%'
      and p.proacl::text ~ '(^|,)\{?=X/'),
  0,
  'Aucune fonction de public n''est exécutable par PUBLIC'
);

-- --- Appels interdits, tentés pour de vrai ---------------------------------
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select throws_ok(
  $$select public.app_now()$$,
  '42501',
  null,
  'Un visiteur anonyme ne peut pas appeler app_now'
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000dead')$$,
  '42501',
  null,
  'Un visiteur anonyme ne peut pas appeler delete_account'
);

reset role;

-- --- Protection du dernier administrateur ----------------------------------
-- Le seed ne crée qu'un seul admin : c'est exactement la situation à protéger.
select is(
  (select count(*)::int from public.staff_members where role = 'admin'),
  1,
  'La base de démonstration ne compte qu''un administrateur'
);

select throws_ok(
  $$delete from public.staff_members where role = 'admin'$$,
  '23001',
  null,
  'Le dernier administrateur ne peut pas être supprimé'
);

select throws_ok(
  $$update public.staff_members set role = 'support' where role = 'admin'$$,
  '23001',
  null,
  'Le dernier administrateur ne peut pas être rétrogradé'
);

-- Avec un successeur, le retrait redevient possible.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values (
  '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000a9',
  'authenticated', 'authenticated', 'admin2@overlearn.test', '', now(), now(),
  '', '', '', '', '', '', '', ''
);

insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000000a9', 'admin');

select lives_ok(
  $$delete from public.staff_members
     where role = 'admin' and user_id <> '00000000-0000-4000-8000-0000000000a9'$$,
  'Une fois un successeur nommé, l''ancien administrateur peut être retiré'
);

select * from finish();
rollback;
