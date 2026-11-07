-- Phase 3c : équipe, journal d'audit et assistance.
--
-- Ce que ces tests cherchent à casser : se nommer soi-même, retirer le dernier
-- administrateur, effacer le journal, et lire le travail d'un enfant depuis
-- l'écran d'assistance.
begin;
create extension if not exists pgtap with schema extensions;

select plan(30);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000008a001',
   'authenticated', 'authenticated', 'p3c.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000008a002',
   'authenticated', 'authenticated', 'p3c.admin2@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000008a003',
   'authenticated', 'authenticated', 'p3c.support@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000008a004',
   'authenticated', 'authenticated', 'p3c.famille@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000008a005',
   'authenticated', 'authenticated', 'p3c.sansrole@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000008a001', 'admin'),
  ('00000000-0000-4000-8000-00000008a003', 'support');

-- Une famille avec deux enfants, pour l'écran d'assistance.
insert into public.children (parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000008a004', 'Aminata', 'cm1'),
  ('00000000-0000-4000-8000-00000008a004', 'Ousmane', '6e');

-- ================================================ le journal s'écrit tout seul
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Un changement de réglage laisse une trace, sans que personne l'écrive.
select lives_ok(
  $$update public.app_settings set value = '3' where key = 'attempts_max_tries_per_item'$$,
  'Un administrateur change un réglage'
);

select is(
  (select count(*)::int from public.admin_audit_log
    where action = 'setting_changed' and entity_id = 'attempts_max_tries_per_item'),
  1,
  'Et le journal l''a inscrit sans qu''aucun écran ait eu à y penser'
);

select is(
  (select details ->> 'to' from public.admin_audit_log
    where action = 'setting_changed' and entity_id = 'attempts_max_tries_per_item'),
  '3',
  'Avec la nouvelle valeur'
);

select is(
  (select actor_id from public.admin_audit_log
    where action = 'setting_changed' and entity_id = 'attempts_max_tries_per_item'),
  '00000000-0000-4000-8000-00000008a001'::uuid,
  'Et son auteur : c''est toute la raison d''être du journal'
);

-- Une écriture qui ne change rien n'inscrit rien.
select lives_ok(
  $$update public.app_settings set value = '3' where key = 'attempts_max_tries_per_item'$$,
  'Réenregistrer la même valeur est permis'
);

-- Compté SUR LA CLÉ testée, et non sur toutes les clés : le jeu de données
-- local change lui aussi des réglages (il ouvre les outils de simulation), et
-- un test qui compte tout casse dès qu'un réglage de plus est posé ailleurs.
select is(
  (select count(*)::int from public.admin_audit_log
    where action = 'setting_changed' and entity_id = 'attempts_max_tries_per_item'),
  1,
  'Mais n''ajoute pas de ligne au journal : un journal rempli de non-événements ne se lit plus'
);

-- Le journal ne se modifie ni ne s'efface, même par un administrateur. Un
-- journal qu'on peut réécrire n'est pas un journal.
select throws_ok(
  $$delete from public.admin_audit_log$$,
  '42501',
  null,
  'Un administrateur n''efface pas le journal'
);

select throws_ok(
  $$insert into public.admin_audit_log (action, entity_type, entity_id)
    values ('invente', 'rien', 'rien')$$,
  '42501',
  null,
  'Ni n''y ajoute une ligne à la main'
);

select throws_ok(
  $$update public.admin_audit_log set action = 'autre chose'$$,
  '42501',
  null,
  'Ni ne réécrit une ligne existante'
);

-- ================================================ nommer et retirer
-- Comptage sur NOS fixtures et non sur toute la table : le jeu de
-- démonstration contient déjà un éditeur et un administrateur, et un test qui
-- compterait « exactement deux » casserait au premier compte ajouté au seed.
select is(
  (select count(*)::int from public.staff_list()
    where user_id in ('00000000-0000-4000-8000-00000008a001',
                      '00000000-0000-4000-8000-00000008a003')),
  2,
  'La liste de l''équipe rend les membres avec leur adresse'
);

select isnt(
  (select email from public.staff_list()
    where user_id = '00000000-0000-4000-8000-00000008a003'),
  null,
  'Et l''adresse vient bien d''auth.users, hors de portée d''un client'
);

select is(
  public.grant_staff_role('p3c.admin2@overlearn.test', 'admin'),
  '00000000-0000-4000-8000-00000008a002'::uuid,
  'Un administrateur nomme un autre administrateur PAR ADRESSE'
);

select is(
  (select count(*)::int from public.admin_audit_log
    where action = 'staff_role_granted'
      and entity_id = '00000000-0000-4000-8000-00000008a002'),
  1,
  'Et la nomination est inscrite au journal'
);

select throws_ok(
  $$select public.grant_staff_role('personne@overlearn.test', 'editor')$$,
  'OL040',
  null,
  'On ne nomme pas une adresse sans compte : la personne s''inscrit elle-même, et choisit son mot de passe'
);

select lives_ok(
  $$select public.revoke_staff_role('00000000-0000-4000-8000-00000008a002')$$,
  'Retirer un administrateur quand il en reste un autre : permis'
);

select throws_ok(
  $$select public.revoke_staff_role('00000000-0000-4000-8000-00000008a005')$$,
  'OL034',
  null,
  'Retirer un rôle à quelqu''un qui n''en a pas est refusé, pas ignoré en silence'
);

-- Le dernier administrateur est protégé depuis la phase 0. Pour le vérifier
-- ici, il faut d'abord qu'il soit vraiment le dernier : le jeu de
-- démonstration en contient un autre.
set local role postgres;
select set_config('request.jwt.claims', '', true);

delete from public.staff_members
 where user_id <> '00000000-0000-4000-8000-00000008a001'
   and role = 'admin';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.revoke_staff_role('00000000-0000-4000-8000-00000008a001')$$,
  '23001',
  null,
  'Retirer le DERNIER administrateur est refusé : sans lui, plus personne ne pourrait en nommer un'
);

-- ================================================ ce qui est fermé
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a005', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.grant_staff_role('p3c.sansrole@overlearn.test', 'admin')$$,
  'OL032',
  null,
  'Un compte sans rôle ne se nomme pas administrateur lui-même'
);

select is(
  (select count(*)::int from public.staff_list()),
  0,
  'Et il ne lit pas la liste de l''équipe : la fonction vérifie l''appelant dans sa clause WHERE'
);

select is(
  (select count(*)::int from public.admin_audit_log),
  0,
  'Ni le journal'
);

-- Le rôle `support` n'est pas un rôle d'administration.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a003', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.grant_staff_role('p3c.sansrole@overlearn.test', 'editor')$$,
  'OL032',
  null,
  'L''assistance ne nomme personne'
);

select is(
  (select count(*)::int from public.admin_audit_log),
  0,
  'Et ne lit pas le journal'
);

-- ================================================ l'assistance
select isnt(
  public.find_family('p3c.famille@overlearn.test'),
  null,
  'L''assistance retrouve un compte par son adresse exacte'
);

select is(
  jsonb_array_length(public.find_family('p3c.famille@overlearn.test') -> 'children'),
  2,
  'Avec ses deux profils enfants'
);

-- Ce que l'assistance voit d'un enfant : prénom et niveau. Rien d'autre
-- n'existe en base, et rien d'autre ne sort d'ici.
select is(
  (select array_agg(k order by k)
     from jsonb_object_keys(
            public.find_family('p3c.famille@overlearn.test') -> 'children' -> 0
          ) as k),
  array['first_name', 'level_code'],
  'Prénom et niveau, rien d''autre : ni réponses, ni messages, ni avatar'
);

select is(
  public.find_family('inconnue@overlearn.test'),
  null,
  'Une adresse inconnue rend « rien », pas une erreur : c''est une recherche'
);

-- La consultation d'un dossier famille est elle-même tracée. On la relit en
-- administrateur, puisque l'assistance ne lit pas le journal.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  (select count(*) from public.admin_audit_log
    where action = 'family_viewed'
      and entity_id = '00000000-0000-4000-8000-00000008a004') > 0,
  'Chaque consultation d''un dossier famille est inscrite : savoir qui a regardé quel dossier est le minimum'
);

-- Un parent, lui, ne cherche personne.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000008a004', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.find_family('p3c.famille@overlearn.test')$$,
  'OL033',
  null,
  'Un parent ne cherche aucun compte, pas même le sien : cette porte est celle de l''assistance'
);

-- ================================================ la conservation
set local role postgres;
select set_config('request.jwt.claims', '', true);

select throws_ok(
  $$update public.app_settings set value = '10' where key = 'admin_audit_keep_days'$$,
  '23514',
  null,
  'Dix jours de journal : refusé — une enquête sur un incident ancien deviendrait impossible'
);

select ok(
  exists (select 1 from public.maintenance_jobs()
           where jobname = 'overlearn-purge-admin-audit-log' and active),
  'La purge du journal est programmée'
);

select * from finish();
rollback;
