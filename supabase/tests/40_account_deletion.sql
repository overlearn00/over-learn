-- RGPD : suppression complète en cascade, et personne d'autre que le parent
-- (ou un admin) ne peut la déclencher.
begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000d1', 'authenticated', 'authenticated', 'suppr.a@overlearn.test', '', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000000d2', 'authenticated', 'authenticated', 'suppr.b@overlearn.test', '', now(), now());

insert into public.children (parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000000d1', 'Enfant1', '4e'),
  ('00000000-0000-4000-8000-0000000000d1', 'Enfant2', '6e');

insert into public.consents (parent_id, terms_version, privacy_version)
values ('00000000-0000-4000-8000-0000000000d1', 'cgu-test', 'conf-test');

-- Un autre parent ne peut pas supprimer le compte voisin.
set local role authenticated;
-- `amr` : la trace d'authentification que delete_account exige désormais
-- récente (moins de cinq minutes). Voir 20261106150400_parent_pin_reset.sql.
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000000d2',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now()))))
  )::text,
  true
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-0000000000d1', 'SUPPRIMER')$$,
  '42501',
  null,
  'Un parent ne peut pas supprimer le compte d''un autre'
);

-- Le parent lui-même peut.
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000000d1',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now()))))
  )::text,
  true
);

-- Le mot de confirmation est désormais comparé PAR LA BASE (OL068, ADR 0055) :
-- sans lui, la suppression est refusée. Ce compte n'a pas de code parental,
-- donc `verify_parent_pin` rend « ok » — un compte sans code est un compte sans
-- enfant créé par un client, puisque le trigger children_require_onboarding
-- l'exige (OL006). Les cas du mot et du code ont leur propre fichier (C2).
select lives_ok(
  $$select public.delete_account('00000000-0000-4000-8000-0000000000d1', 'SUPPRIMER')$$,
  'Le parent peut supprimer son propre compte'
);

reset role;

select is(
  (select count(*)::int from public.parents where id = '00000000-0000-4000-8000-0000000000d1'),
  0,
  'Le profil parent a disparu'
);

select is(
  (select count(*)::int from public.children where parent_id = '00000000-0000-4000-8000-0000000000d1'),
  0,
  'Les profils enfants ont disparu en cascade'
);

select is(
  (select count(*)::int from auth.users where id = '00000000-0000-4000-8000-0000000000d1'),
  0,
  'Le compte d''authentification a disparu'
);

-- La trace de suppression existe, et ne contient aucune donnée personnelle.
select is(
  (select children_count from public.account_deletion_events order by occurred_at desc limit 1),
  2,
  'Une trace sans donnée personnelle enregistre la suppression'
);

select * from finish();
rollback;
