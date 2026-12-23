-- LE PARENT RÈGLE SA PRÉFÉRENCE DE MESSAGES, ET SEULEMENT LA SIENNE.
--
-- Ce que ces tests cherchent à casser : une préférence qui ne s'écrit pas,
-- celle d'un autre compte qui s'écrirait, des réglages refusés
-- par la contrainte de fuseau, et un grant qui aurait emporté
-- d'autres colonnes de `parents` avec lui.
begin;
create extension if not exists pgtap with schema extensions;

select plan(8);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e1a01',
   'authenticated', 'authenticated', 'messages.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000e1a02',
   'authenticated', 'authenticated', 'messages.voisin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000e1a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

select is(
  (select notification_prefs ->> 'in_app' from public.parents where id = auth.uid()),
  'true',
  'Le parent lit sa préférence, active par défaut'
);

select lives_ok(
  $$update public.parents
       set notification_prefs = '{"in_app": false, "email": false}'::jsonb
     where id = auth.uid()$$,
  'Le parent change sa préférence'
);

select is(
  (select notification_prefs ->> 'in_app' from public.parents where id = auth.uid()),
  'false',
  'Et son choix est bien enregistré'
);

-- La contrainte de fuseau s'évalue à chaque écriture : les réglages du compte
-- passent par le même chemin et doivent passer aussi.
select lives_ok(
  $$update public.parents
       set display_name = 'Famille Test', locale = 'en'
     where id = auth.uid()$$,
  'Le parent enregistre son nom affiché et sa langue'
);

select is(
  (select display_name || ' / ' || locale from public.parents where id = auth.uid()),
  'Famille Test / en',
  'Et ces deux réglages sont bien enregistrés'
);

-- La RLS filtre : aucune erreur, mais aucune ligne touchée.
update public.parents
   set notification_prefs = '{"in_app": false, "email": false}'::jsonb
 where id = '00000000-0000-4000-8000-0000000e1a02';

reset role;

select is(
  (select notification_prefs ->> 'in_app' from public.parents
    where id = '00000000-0000-4000-8000-0000000e1a02'),
  'true',
  'La préférence d''un autre parent ne bouge pas'
);

select ok(
  not pg_catalog.has_column_privilege(
    'anon', 'public.parents', 'notification_prefs', 'SELECT'
  ),
  'Un visiteur anonyme ne lit pas cette colonne'
);

select ok(
  not pg_catalog.has_column_privilege(
    'authenticated', 'public.parents', 'pin_hash', 'SELECT'
  )
  and not pg_catalog.has_column_privilege(
    'authenticated', 'public.parents', 'is_test_account', 'UPDATE'
  ),
  'Le code parental reste illisible, et le compte de test hors de portée'
);

select * from finish();
rollback;
