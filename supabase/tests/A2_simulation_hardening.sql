-- Audit de la phase 4 : on ne transforme pas une famille réelle en compte de test.
--
-- LE DÉFAUT QUE CES TESTS FERMENT. `setup_test_family` acceptait n'importe quel
-- compte parent existant : un administrateur, ou une session d'administrateur
-- volée, pouvait désigner une FAMILLE RÉELLE. Le drapeau passait à true, le
-- code parental était écrasé, un consentement était inscrit à sa place — et à
-- partir de là tout devenait permis sur ce compte : déplacer son heure, lire le
-- travail de ses enfants, effacer leur progression.
--
-- Ce qui manquait n'était pas « qui appelle », mais « SUR QUOI ».
--
-- Chaque test ci-dessous tente le passage interdit et vérifie l'échec, y
-- compris par ÉCRITURE DIRECTE dans la table : le trigger est la vraie
-- barrière, les contrôles des fonctions n'en sont que la version lisible.
begin;
create extension if not exists pgtap with schema extensions;

select plan(23);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2001',
   'authenticated', 'authenticated', 'p4audit.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2002',
   'authenticated', 'authenticated', 'p4audit.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  -- UNE FAMILLE RÉELLE : adresse ordinaire, un enfant, un consentement.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2003',
   'authenticated', 'authenticated', 'famille.reelle@exemple.fr', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  -- Un compte NEUF dans un domaine réservé : le seul cas acceptable.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2004',
   'authenticated', 'authenticated', 'p4audit.neuf@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  -- Domaine réservé, mais le compte a deux jours.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2005',
   'authenticated', 'authenticated', 'p4audit.vieux@overlearn.test', '',
   now() - interval '2 days', now(),
   '', '', '', '', '', '', '', ''),
  -- Domaine réservé, compte neuf, mais déjà un enfant.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2006',
   'authenticated', 'authenticated', 'p4audit.habite@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  -- Adresse ordinaire, compte neuf et vide : le domaine seul doit suffire à
  -- refuser.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a2007',
   'authenticated', 'authenticated', 'p4audit.neuf@exemple.fr', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000a2001', 'admin'),
  ('00000000-0000-4000-8000-0000000a2002', 'editor');

insert into public.children (parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000a2003', 'Enfant réel', 'ce2'),
  ('00000000-0000-4000-8000-0000000a2006', 'Déjà là', 'ce2');

insert into public.consents (parent_id, terms_version, privacy_version) values
  ('00000000-0000-4000-8000-0000000a2003', 'cgu-2026-01', 'confidentialite-2026-01');

-- ============================================ la règle, telle quelle
select ok(
  public.is_reserved_test_email('quelquun@overlearn.test'),
  'Une adresse en .test est reconnue comme réservée aux comptes de test'
);

select ok(
  not public.is_reserved_test_email('famille.reelle@exemple.fr'),
  'Une adresse ordinaire ne l''est pas : c''est ce qui protège les familles réelles'
);

select ok(
  not public.is_reserved_test_email(null),
  'Une adresse absente n''ouvre pas la porte'
);

-- ============================================ le trigger, écriture directe
-- CE GROUPE EST LE CŒUR DU FICHIER. On n'appelle aucune fonction : on écrit
-- dans la table, comme le ferait un correctif urgent ou une fonction ajoutée
-- demain par quelqu'un qui n'aura pas lu la migration.
set local role postgres;

select throws_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-0000000a2003'$$,
  'OL055',
  null,
  'Une FAMILLE RÉELLE ne devient pas un compte de test, même par écriture directe dans la table'
);

select ok(
  not (select is_test_account from public.parents
        where id = '00000000-0000-4000-8000-0000000a2003'),
  'Et le drapeau n''a pas bougé'
);

select throws_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-0000000a2005'$$,
  'OL056',
  null,
  'Un compte de deux jours est refusé : la fenêtre est de dix minutes, pour qu''un compte déjà vivant ne puisse pas être repris'
);

select throws_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-0000000a2006'$$,
  'OL056',
  null,
  'Un compte qui a déjà un enfant est refusé, même neuf et dans le domaine réservé'
);

select lives_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-0000000a2004'$$,
  'Un compte neuf, vide et dans le domaine réservé est accepté : la règle n''interdit pas le cas légitime'
);

-- Le chemin INVERSE reste libre : il retire des pouvoirs, il n'en donne pas.
select lives_ok(
  $$update public.parents set is_test_account = false
     where id = '00000000-0000-4000-8000-0000000a2004'$$,
  'Un compte de test peut redevenir un compte ordinaire'
);

-- Et il ne peut pas repasser à true une fois qu'il a vécu : le compte a
-- maintenant un consentement, posé par le test suivant. On vérifie d'abord
-- qu'un aller-retour immédiat marche encore (le compte est toujours vide).
select lives_ok(
  $$update public.parents set is_test_account = true
     where id = '00000000-0000-4000-8000-0000000a2004'$$,
  'Puis redevenir un compte de test, tant qu''il est resté neuf et vide'
);

-- ============================================ setup_test_family
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a2001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a2003', 'Famille volée', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'OL055',
  null,
  'La fonction refuse une famille réelle, et le dit clairement plutôt que de laisser le trigger parler'
);

-- Lecture des TABLES : avec le rôle de la base, puisqu'un client n'a pas le
-- droit de lire la ligne d'un autre compte. Ce qu'on vérifie ici est l'effet du
-- refus, pas un droit de lecture.
set local role postgres;

select is(
  (select pin_hash is null from public.parents
    where id = '00000000-0000-4000-8000-0000000a2003'),
  true,
  'Le code parental de la famille réelle n''a PAS été écrasé : c''était le vrai dégât du défaut'
);

select is(
  (select count(*)::int from public.consents
    where parent_id = '00000000-0000-4000-8000-0000000a2003'),
  1,
  'Et aucun consentement n''a été ajouté à sa place'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a2001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a2007', 'Famille hors domaine', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'OL055',
  null,
  'Un compte neuf et vide mais hors domaine réservé est refusé : le domaine suffit à refuser'
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a2005', 'Famille ancienne', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'OL056',
  null,
  'Un compte ancien est refusé'
);

select lives_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a2004', 'Famille de test', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'Le cas légitime passe : compte neuf, vide, domaine réservé'
);

-- ============================================ l'adresse vue par l'écran
select ok(
  public.test_account_email_allowed('nouvelle@overlearn.test'),
  'L''écran peut vérifier une adresse AVANT de créer le compte : sans cela, un refus laisserait un compte orphelin'
);

select ok(
  not public.test_account_email_allowed('nouvelle@exemple.fr'),
  'Et une adresse ordinaire est refusée avant toute création'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a2002',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.test_account_email_allowed('nouvelle@overlearn.test')$$,
  'OL033',
  null,
  'Un éditeur ne sonde pas la liste des domaines réservés'
);

-- ============================================ l'interrupteur
set local role postgres;
update public.app_settings set value = 'false'::jsonb where key = 'simulation_enabled';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a2001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.test_families()$$,
  'OL054',
  null,
  'Simulation fermée : la liste des familles de test est refusée'
);

select throws_ok(
  $$select public.set_test_time_offset('00000000-0000-4000-8000-0000000a2004', 86400)$$,
  'OL054',
  null,
  'Simulation fermée : l''heure ne se déplace plus, même sur un compte de test'
);

select throws_ok(
  $$select public.reset_test_family('00000000-0000-4000-8000-0000000a2004')$$,
  'OL054',
  null,
  'Simulation fermée : aucune remise à zéro'
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a2004', 'Famille', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'OL054',
  null,
  'Simulation fermée : aucune famille de test ne se crée'
);

select * from finish();
rollback;
