-- Lecture des profils enfants, et les deux suppressions de la famille.
--
-- Chaque règle est testée en TENTANT de la contourner : lire l'enfant d'une
-- autre famille avec un compte d'équipe, supprimer un profil sans le code
-- parental, supprimer un compte avec le mot d'une autre langue, ou passer à
-- côté de la fonction par un `delete` direct.
--
-- Deux précautions de méthode, apprises dans ce dépôt :
--
--  * `throws_ok` exécute son instruction dans un SAVEPOINT qui est ANNULÉ. Il
--    est donc interdit pour tout ce qui doit laisser une trace — un essai de
--    code faux, par exemple. Ces appels-là sont faits directement, avec `is`.
--  * `is_staff` exige `aal2` : sans second facteur dans les claims, le compte
--    d'équipe ne serait qu'une famille, et le cas qui a cassé ne serait pas
--    reproduit.
begin;
create extension if not exists pgtap with schema extensions;

select plan(40);

-- ------------------------------------------------------------------ fixtures
-- Insérés sans session : `children_require_onboarding` ne s'applique pas
-- (migrations, seed, clé de service), donc aucun consentement ni code n'est
-- exigé pour poser les fixtures.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f001',
   'authenticated', 'authenticated', 'famille.une@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f002',
   'authenticated', 'authenticated', 'famille.deux@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f003',
   'authenticated', 'authenticated', 'famille.et.equipe@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f004',
   'authenticated', 'authenticated', 'famille.trois@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000f005',
   'authenticated', 'authenticated', 'admin.suppression@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- La deuxième famille parle anglais : c'est elle qui prouve que le mot attendu
-- est celui de la langue DU COMPTE.
update public.parents set locale = 'en' where id = '00000000-0000-4000-8000-00000000f002';

-- Le compte à la fois famille et équipe (audit de la PR 18, point 3).
insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000000f003', 'support'),
  ('00000000-0000-4000-8000-00000000f005', 'admin');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000000c101', '00000000-0000-4000-8000-00000000f001', 'Lina', 'ce2'),
  ('00000000-0000-4000-8000-00000000c102', '00000000-0000-4000-8000-00000000f001', 'Noé', 'cm1'),
  ('00000000-0000-4000-8000-00000000c103', '00000000-0000-4000-8000-00000000f002', 'Mia', '6e'),
  ('00000000-0000-4000-8000-00000000c104', '00000000-0000-4000-8000-00000000f003', 'Sacha', 'ce2'),
  ('00000000-0000-4000-8000-00000000c105', '00000000-0000-4000-8000-00000000f004', 'Tao', '4e');

-- ===========================================================================
-- 1. LA LECTURE : UN COMPTE FAMILLE ET ÉQUIPE NE VOIT QUE SES ENFANTS
-- ===========================================================================
-- La RLS ne rend plus à l'équipe que sa famille (ADR 0097). On l'ouvre le temps de
-- cette section, pour éprouver le filtre des deux fonctions tout seul.
create policy c2_lecture_ouverte on public.children for select to authenticated using (true);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f003',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

-- Le préalable, sans lequel le test suivant ne prouverait rien.
select ok(
  (select count(*) from public.children) > 1,
  'Préalable : la RLS, ouverte ici, laisse ce compte lire tous les enfants'
);

select is(
  jsonb_array_length(public.children_for_device()),
  1,
  'children_for_device ne rend que les enfants du compte, même pour un compte d''équipe'
);

select is(
  public.children_for_device() -> 0 ->> 'first_name',
  'Sacha',
  'Et c''est bien son enfant à lui'
);

select is(
  public.child_for_device('00000000-0000-4000-8000-00000000c101'),
  null,
  'child_for_device rend null pour l''enfant d''une autre famille'
);

select isnt(
  public.child_for_device('00000000-0000-4000-8000-00000000c104'),
  null,
  'child_for_device rend bien son propre enfant'
);

select is(
  public.child_for_device('00000000-0000-4000-8000-00000000c104') ->> 'level_code',
  'ce2',
  'Le profil rendu porte le niveau de l''enfant'
);

-- La section est finie : la suite se joue avec les seules politiques réelles.
reset role;
drop policy c2_lecture_ouverte on public.children;
set local role authenticated;

-- ===========================================================================
-- 2. LA PORTE DIRECTE EST FERMÉE
--
-- C'est la preuve que la garde du code parental ne se contourne pas : tant
-- qu'un client authentifié peut supprimer en passant par la table, la fonction
-- n'est qu'une politesse.
-- ===========================================================================
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f001',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(
      json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now())))
    )
  )::text,
  true
);

select is(
  has_table_privilege('authenticated', 'public.children', 'delete'),
  false,
  'Le rôle authenticated n''a plus le privilège DELETE sur children'
);

select throws_ok(
  $$delete from public.children where id = '00000000-0000-4000-8000-00000000c102'$$,
  '42501',
  null,
  'Un parent ne peut pas supprimer SON PROPRE enfant directement : la fonction est le seul chemin'
);

select is(
  (select count(*)::int from public.children
    where parent_id = '00000000-0000-4000-8000-00000000f001'),
  2,
  'Et rien n''a été supprimé'
);

-- ===========================================================================
-- 3. `delete_child` : LA FILIATION, PUIS LE CODE PARENTAL
-- ===========================================================================
select is(public.set_parent_pin('4242'), 'ok', 'La première famille pose son code');

select throws_ok(
  $$select public.delete_child('00000000-0000-4000-8000-00000000c103', '4242')$$,
  'OL067',
  null,
  'Supprimer l''enfant d''une autre famille est refusé, même avec son propre code'
);

-- Appel DIRECT et non throws_ok : l'échec de code doit survivre à l'appel.
select is(
  public.delete_child('00000000-0000-4000-8000-00000000c102', '0000'),
  'wrong_pin',
  'Un code faux refuse la suppression, par un statut'
);

-- `reset role` pour lire le compteur : `parent_pin_attempts` n'est lisible par
-- aucun client (ADR 0097), et sous le rôle
-- `authenticated` la lecture rendrait zéro ligne — un test qui passerait sans
-- rien prouver. Les claims, elles, survivent au changement de rôle.
reset role;
select is(
  (select failed_count from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000f001'),
  1,
  'Et il est COMPTÉ : c''est ce que l''exception aurait effacé'
);
set local role authenticated;

select is(
  (select count(*)::int from public.children
    where id = '00000000-0000-4000-8000-00000000c102'),
  1,
  'Le profil est toujours là après un code faux'
);

select is(
  public.delete_child('00000000-0000-4000-8000-00000000c102', '4242'),
  'ok',
  'Avec le bon code, le profil est supprimé'
);

select is(
  (select count(*)::int from public.children
    where id = '00000000-0000-4000-8000-00000000c102'),
  0,
  'Et il a bien disparu'
);

-- Le verrou : la suppression d'un profil partage le compteur de la porte du
-- code. Cinq essais, et le cinquième l'annonce.
select ok(
  public.delete_child('00000000-0000-4000-8000-00000000c101', '0001') = 'wrong_pin'
    and public.delete_child('00000000-0000-4000-8000-00000000c101', '0002') = 'wrong_pin'
    and public.delete_child('00000000-0000-4000-8000-00000000c101', '0003') = 'wrong_pin'
    and public.delete_child('00000000-0000-4000-8000-00000000c101', '0004') = 'wrong_pin'
    and public.delete_child('00000000-0000-4000-8000-00000000c101', '0005') = 'locked',
  'Cinq codes faux verrouillent, et le cinquième essai l''annonce'
);

select throws_ok(
  $$select public.delete_child('00000000-0000-4000-8000-00000000c101', '4242')$$,
  'OL001',
  null,
  'Pendant le verrouillage, même le bon code ne supprime pas'
);

select is(
  (select count(*)::int from public.children
    where id = '00000000-0000-4000-8000-00000000c101'),
  1,
  'Le profil a survécu aux six tentatives'
);

-- ===========================================================================
-- 4. `delete_account` : LE MOT DE LA LANGUE DU COMPTE, PUIS LE CODE
--
-- La deuxième famille est en anglais : son mot est `DELETE`, pas `SUPPRIMER`.
-- ===========================================================================
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f002',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(
      json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now())))
    )
  )::text,
  true
);

select is(public.set_parent_pin('7777'), 'ok', 'La deuxième famille pose son code');

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f002', 'SUPPRIMER', '7777')$$,
  'OL068',
  null,
  'Le mot d''une AUTRE langue est refusé : la base lit parents.locale'
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f002', 'delete', '7777')$$,
  'OL068',
  null,
  'La mauvaise casse est refusée — le défaut de la recette du 11 novembre 2026'
);

select is(
  public.delete_account('00000000-0000-4000-8000-00000000f002', 'DELETE', '0000'),
  'wrong_pin',
  'Le mot juste ne suffit pas : le code parental est demandé'
);

reset role;
select is(
  (select failed_count from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000f002'),
  1,
  'Et cet essai est compté, lui aussi'
);
set local role authenticated;

select is(
  (select count(*)::int from public.parents
    where id = '00000000-0000-4000-8000-00000000f002'),
  1,
  'Le compte est toujours là'
);

select is(
  public.delete_account('00000000-0000-4000-8000-00000000f002', 'DELETE', '7777'),
  'ok',
  'Le mot exact et le bon code suppriment le compte'
);

select is(
  (select count(*)::int from public.parents
    where id = '00000000-0000-4000-8000-00000000f002'),
  0,
  'Et il a bien disparu'
);

-- ===========================================================================
-- 5. OL004 : LA CONNEXION ANCIENNE EST TOUJOURS REFUSÉE (non-régression)
--
-- Et elle est refusée AVANT le code : une connexion trop vieille ne doit pas
-- faire compter un essai.
-- ===========================================================================
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f004',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())) - 3600,
    'amr', json_build_array(
      json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now())) - 3600)
    )
  )::text,
  true
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f004', 'SUPPRIMER', '4242')$$,
  'OL004',
  null,
  'Une connexion de plus de cinq minutes est refusée, mot et code corrects ou non'
);

reset role;
select is(
  (select count(*)::int from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000f004'),
  0,
  'Et aucun essai de code n''a été compté : le refus arrive avant'
);
set local role authenticated;

-- ===========================================================================
-- 6. LE CHEMIN ÉQUIPE : PAS DE CODE PARENTAL, MAIS LE MOT
--
-- Un administrateur n'a pas le code de la famille qu'il supprime — c'est tout
-- l'intérêt d'un code parental. Il reste soumis au mot de confirmation.
-- ===========================================================================
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f005',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f004', 'nimporte')$$,
  'OL068',
  null,
  'Un administrateur est soumis au mot de confirmation'
);

select is(
  public.delete_account('00000000-0000-4000-8000-00000000f004', 'SUPPRIMER'),
  'ok',
  'Avec le mot, un administrateur supprime sans code parental ni connexion fraîche'
);

select is(
  (select count(*)::int from public.parents
    where id = '00000000-0000-4000-8000-00000000f004'),
  0,
  'Le compte de la famille a disparu'
);

-- Compté, et non « la dernière ligne » : les deux suppressions de ce fichier
-- ont lieu dans la MÊME transaction, donc `occurred_at` est identique pour les
-- deux et un `order by occurred_at desc limit 1` en choisirait une au hasard.
reset role;
select is(
  (select count(*)::int from public.account_deletion_events where deleted_by = 'admin'),
  1,
  'Et la trace dit que c''est l''équipe qui a supprimé'
);

-- ===========================================================================
-- 7. UN MOT ATTENDU QUI N'EST PLUS UN MOT (audit de la PR 32)
--
-- `settings.delete.keyword` est une ligne de `ui_strings`, donc modifiable
-- depuis l'administration. Deux couches la protègent, et on éprouve les deux.
-- ===========================================================================
reset role;
-- Écrire ces textes SANS session, comme le font une migration et le seed :
-- `ui_strings_role_guard` réserve l'écriture aux rôles d'équipe (OL036), et le
-- compte de cette section n'en est pas un. Ce qu'on éprouve ici est la garde du
-- MOT, pas celle du rôle — elle a son propre fichier.
select set_config('request.jwt.claims', json_build_object('role', 'authenticated')::text, true);

-- Première couche : la table refuse une valeur vide.
select throws_ok(
  $$update public.ui_strings set value = ''
     where key = 'settings.delete.keyword' and lang = 'fr'$$,
  '23514',
  null,
  'La table refuse de vider le mot de confirmation (ui_strings_value_not_blank)'
);

-- Seconde couche : celle qui tient si la première saute. L'écriture refuse
-- aujourd'hui un mot de deux lettres (OL075, ADR 0096) : on suspend cette règle
-- pour éprouver la garde de `delete_account` toute seule.
alter table public.ui_strings disable trigger ui_strings_confirmation_word;
update public.ui_strings set value = 'Zo'
 where key = 'settings.delete.keyword' and lang = 'fr';
alter table public.ui_strings enable trigger ui_strings_confirmation_word;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f001',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(
      json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now())))
    )
  )::text,
  true
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f001', 'Zo', '4242')$$,
  'OL068',
  null,
  'Un mot attendu de deux lettres est refusé, même recopié exactement'
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f001', '', '4242')$$,
  'OL068',
  null,
  'Et un champ vide ne supprime pas davantage : la comparaison '''' = '''' ne peut pas arriver'
);

select is(
  (select count(*)::int from public.parents
    where id = '00000000-0000-4000-8000-00000000f001'),
  1,
  'Le compte est toujours là'
);

-- Le mot remis, le cas normal refuse toujours pour la bonne raison — ici le
-- verrou du code, posé plus haut dans ce fichier.
reset role;
select set_config('request.jwt.claims', json_build_object('role', 'authenticated')::text, true);
update public.ui_strings set value = 'SUPPRIMER'
 where key = 'settings.delete.keyword' and lang = 'fr';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-00000000f001',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(
      json_build_object('method', 'password', 'timestamp', floor(extract(epoch from now())))
    )
  )::text,
  true
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-00000000f001', 'SUPPRIMER', '4242')$$,
  'OL001',
  null,
  'Avec le mot rétabli, le refus redevient celui du code : la garde du mot ne masque rien'
);

-- ===========================================================================
-- 8. SANS SESSION, RIEN NE SORT
-- ===========================================================================
reset role;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('role', 'authenticated')::text, true);

select is(
  public.children_for_device(),
  '[]'::jsonb,
  'Sans session, children_for_device ne rend aucun profil'
);

select throws_ok(
  $$select public.delete_child('00000000-0000-4000-8000-00000000c101', '4242')$$,
  '42501',
  null,
  'Sans session, delete_child refuse'
);

select * from finish();
rollback;
