-- Phase 4 : outils de simulation, plafond d'import, série de sept jours.
--
-- Ce que ces tests cherchent à casser :
--   - simuler quelque chose sur un compte de FAMILLE RÉELLE ;
--   - se servir des outils de simulation sans être administrateur, ou avec un
--     simple mot de passe ;
--   - lire le travail d'un enfant qui n'appartient pas à une famille de test ;
--   - faire avaler au serveur un import sans borne.
begin;
create extension if not exists pgtap with schema extensions;

select plan(48);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a1001',
   'authenticated', 'authenticated', 'p4.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a1002',
   'authenticated', 'authenticated', 'p4.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a1003',
   'authenticated', 'authenticated', 'p4.famille.test@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000a1004',
   'authenticated', 'authenticated', 'p4.famille.reelle@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000a1001', 'admin'),
  ('00000000-0000-4000-8000-0000000a1002', 'editor');

-- Une famille RÉELLE, pour vérifier tous les refus. Elle n'est jamais marquée
-- compte de test : c'est tout l'objet de la moitié de ce fichier.
insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000a1d99', '00000000-0000-4000-8000-0000000a1004',
   'Enfant réel', 'ce2');

insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-0000000a1f01', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Question de la phase 4.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'published');

-- ================================================ qui peut simuler
set local role authenticated;

-- Un ÉDITEUR, second facteur franchi. Le rôle ne suffit pas : la simulation
-- touche des comptes, pas du contenu.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1002',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.test_families()$$,
  'OL033',
  null,
  'Un éditeur ne voit pas les familles de test : la simulation est un pouvoir sur des comptes'
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a1003', 'Famille', '1234',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  'OL033',
  null,
  'Un éditeur ne crée pas de famille de test'
);

select throws_ok(
  $$select public.set_test_time_offset('00000000-0000-4000-8000-0000000a1003', 86400)$$,
  'OL033',
  null,
  'Un éditeur ne déplace pas l''heure d''un compte'
);

-- Un ADMINISTRATEUR, mais avec son seul mot de passe (aal1).
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1001',
                    'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select throws_ok(
  $$select public.test_families()$$,
  'OL033',
  null,
  'Un administrateur en aal1 ne simule rien : le second facteur vaut aussi pour ces outils'
);

-- ================================================ monter une famille de test
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a1003', 'Famille', '12',
      '[{"first_name":"Awa","level_code":"ce2"}]'::jsonb)$$,
  '23514',
  null,
  'Un code parental à deux chiffres est refusé, comme pour un vrai parent'
);

select throws_ok(
  $$select public.setup_test_family(
      '00000000-0000-4000-8000-0000000a1003', 'Famille', '1234', '[]'::jsonb)$$,
  'OL052',
  null,
  'Une famille de test sans enfant est refusée : elle ne permettrait de tester aucun parcours'
);

select is(
  (select (public.setup_test_family(
      '00000000-0000-4000-8000-0000000a1003', 'Famille de test A', '1234',
      '[{"first_name":"Awa","level_code":"ce2"},
        {"first_name":"Tim","level_code":"4e"}]'::jsonb) ->> 'children')::int),
  2,
  'La famille est préparée avec ses deux enfants'
);

-- Les vérifications qui suivent lisent les TABLES, pas les fonctions. Un
-- client n'a pas le droit de lire la ligne `parents` d'un autre compte — c'est
-- le cloisonnement du produit — donc elles se font avec le rôle de la base.
-- Ce qu'on vérifie ici, c'est l'effet de la fonction, pas un droit de lecture.
set local role postgres;

select ok(
  (select is_test_account from public.parents
    where id = '00000000-0000-4000-8000-0000000a1003'),
  'Le compte porte le drapeau de test : sans lui, son heure resterait figée sur l''horloge réelle'
);

select ok(
  (select pin_hash is not null from public.parents
    where id = '00000000-0000-4000-8000-0000000a1003'),
  'Le code parental est posé : le testeur arrive directement sur le choix du joueur'
);

select ok(
  public.consent_is_current('00000000-0000-4000-8000-0000000a1003'),
  'Le consentement est enregistré aux versions publiées du moment'
);

select is(
  (select count(*)::int from public.children
    where parent_id = '00000000-0000-4000-8000-0000000a1003'),
  2,
  'Les deux profils enfants existent'
);

select is(
  (select count(*)::int from public.admin_audit_log
    where action = 'test_family_created'
      and entity_id = '00000000-0000-4000-8000-0000000a1003'),
  1,
  'La création est inscrite au journal : un compte apparu sans trace serait un compte suspect'
);

-- L'identifiant de l'enfant est relevé ICI, pendant qu'on a le droit de lire
-- la table : les appels qui suivent se font en administrateur, qui ne lit pas
-- les profils enfants des familles.
create temp table p4_awa as
select c.id
  from public.children as c
 where c.parent_id = '00000000-0000-4000-8000-0000000a1003'
   and c.first_name = 'Awa';

grant select on p4_awa to authenticated;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- ================================================ la liste et l'heure
select is(
  (select count(*)::int
     from jsonb_array_elements(public.test_families()) as f
    where f.value ->> 'parent_id' = '00000000-0000-4000-8000-0000000a1003'),
  1,
  'La famille de test figure dans la liste'
);

select is(
  (select count(*)::int
     from jsonb_array_elements(public.test_families()) as f
    where f.value ->> 'parent_id' = '00000000-0000-4000-8000-0000000a1004'),
  0,
  'La famille RÉELLE n''y figure pas : cet écran n''est pas une fenêtre sur les clients'
);

select ok(
  (select abs(extract(epoch from (
            (f.value ->> 'simulated_now')::timestamptz - (f.value ->> 'real_now')::timestamptz
          ))) < 5
     from jsonb_array_elements(public.test_families()) as f
    where f.value ->> 'parent_id' = '00000000-0000-4000-8000-0000000a1003'),
  'Sans décalage, l''heure simulée et l''heure réelle coïncident'
);

select is(
  (select (public.set_test_time_offset(
      '00000000-0000-4000-8000-0000000a1003', 7 * 86400) ->> 'offset_seconds')::int),
  604800,
  'Le décalage de sept jours est accepté sur un compte de test'
);

select ok(
  (select abs(extract(epoch from (
            public.app_now('00000000-0000-4000-8000-0000000a1003') - now()
          )) - 604800) < 5),
  'app_now rend bien l''heure du compte avancée de sept jours : c''est elle que suit la logique métier'
);

select ok(
  (select abs(extract(epoch from (
            (f.value ->> 'simulated_now')::timestamptz - (f.value ->> 'real_now')::timestamptz
          )) - 604800) < 5
     from jsonb_array_elements(public.test_families()) as f
    where f.value ->> 'parent_id' = '00000000-0000-4000-8000-0000000a1003'),
  'L''écran affiche l''heure que la base applique, pas un calcul refait de son côté'
);

-- Le décalage est ABSOLU : un second appel à sept jours ne fait pas quatorze.
select is(
  (select (public.set_test_time_offset(
      '00000000-0000-4000-8000-0000000a1003', 7 * 86400) ->> 'offset_seconds')::int),
  604800,
  'Deux appels à « sept jours » laissent sept jours : le décalage est une valeur, pas une addition'
);

-- ================================================ les comptes réels sont hors d'atteinte
select throws_ok(
  $$select public.set_test_time_offset('00000000-0000-4000-8000-0000000a1004', 86400)$$,
  'OL053',
  null,
  'L''heure d''une famille RÉELLE ne se déplace pas, même pour un administrateur'
);

select throws_ok(
  $$select public.reset_test_family('00000000-0000-4000-8000-0000000a1004')$$,
  'OL053',
  null,
  'Une famille RÉELLE ne se remet pas à zéro : ce serait effacer le travail d''un enfant'
);

select throws_ok(
  $$select public.test_child_view('00000000-0000-4000-8000-0000000a1d99')$$,
  'OL053',
  null,
  'Le travail d''un enfant RÉEL ne s''affiche pas dans la simulation : l''administration ne lit pas les réponses des enfants'
);

select throws_ok(
  $$select public.set_test_time_offset(
      '00000000-0000-4000-8000-0000000affff', 86400)$$,
  'OL034',
  null,
  'Un compte inconnu est refusé avec son propre code, pas avec celui d''un compte réel'
);

-- ================================================ voir comme l'enfant
select is(
  (select (public.test_child_view((select id from p4_awa)) ->> 'answered')::int),
  0,
  'Avant toute réponse, l''instantané de l''enfant est vide'
);

select is(
  (select public.test_child_view((select id from p4_awa)) ->> 'first_name'),
  'Awa',
  'L''instantané porte bien sur l''enfant demandé'
);

select ok(
  (select abs(extract(epoch from (
            (public.test_child_view((select id from p4_awa)) ->> 'simulated_now')::timestamptz
            - now()
          )) - 604800) < 5),
  'Les dates de l''instantané suivent l''heure du compte, pas celle du serveur'
);

select throws_ok(
  $$select public.test_child_view('00000000-0000-4000-8000-0000000affff')$$,
  'OL034',
  null,
  'Un profil inconnu est refusé'
);

-- ================================================ remise à zéro
-- Du travail, des badges et des notifications sur l'enfant de test.
set local role postgres;

insert into public.attempt_sessions (id, child_id, kind, started_at)
select '00000000-0000-4000-8000-0000000a1a01', c.id, 'practice', now()
  from public.children as c
 where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa';

insert into public.attempts (
  session_id, child_id, exercise_id, item_index, attempt_no,
  is_correct, hints_used, started_at, answered_at, outcome
)
select '00000000-0000-4000-8000-0000000a1a01', c.id,
       '00000000-0000-4000-8000-0000000a1f01', g, 1, true, 0,
       now() - make_interval(days => g), now() - make_interval(days => g), 'answered'
  from public.children as c
 cross join generate_series(0, 6) as g
 where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa';

insert into public.notifications (parent_id, kind, created_at)
values ('00000000-0000-4000-8000-0000000a1003', 'badge', now());

-- ================================================ la série de sept jours
select ok(
  (select public.badge_rule_is_met(c.id, '{"type":"streak_days","count":7}'::jsonb)
     from public.children as c
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa'),
  'Sept jours d''affilée satisfont la règle du badge de la semaine entière'
);

select ok(
  not (select public.badge_rule_is_met(c.id, '{"type":"streak_days","count":8}'::jsonb)
         from public.children as c
        where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa'),
  'Huit jours ne sont PAS atteints : la règle compte des jours réels, pas des réponses'
);

select is(
  (select count(*)::int from public.badges
    where code = 'sept-jours' and status = 'published'
      and (rule ->> 'count')::int = 7),
  1,
  'Le badge de la semaine entière est livré publié, avec son seuil en donnée'
);

select is(
  (select unlock_badge_code from public.avatar_items where key = 'medaille'),
  'sept-jours',
  'La médaille est ouverte par ce badge : un badge sans récompense visible ne se remarque pas'
);

select is(
  (select shape_key from public.avatar_items where key = 'medaille'),
  'acc-medaille',
  'La médaille porte une forme que le composant sait dessiner : sans cela, l''enfant gagnerait du vide'
);

-- Personne n'a demandé ce badge : le trigger d'attribution a tourné après
-- l'écriture des tentatives.
select is(
  (select count(*)::int from public.student_badges as sb
     join public.children as c on c.id = sb.child_id
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003'
      and sb.badge_code = 'sept-jours'),
  1,
  'Le badge de la semaine entière tombe tout seul, dès que les sept jours existent'
);

select is(
  (select public.award_badges(c.id)
     from public.children as c
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa'),
  0,
  'Un second passage n''attribue rien : un badge ne se gagne pas deux fois'
);

select ok(
  (select public.avatar_item_is_unlocked(c.id, 'medaille')
     from public.children as c
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003' and c.first_name = 'Awa'),
  'La médaille devient portable une fois le badge gagné'
);

-- Retour à l'administrateur pour la remise à zéro.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select (public.reset_test_family(
      '00000000-0000-4000-8000-0000000a1003') ->> 'sessions')::int),
  1,
  'La remise à zéro rend le compte de ce qu''elle a effacé'
);

set local role postgres;

select is(
  (select count(*)::int from public.attempts as a
     join public.children as c on c.id = a.child_id
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003'),
  0,
  'Les tentatives partent avec leur série : rien à oublier à la main'
);

select is(
  (select count(*)::int from public.student_badges as b
     join public.children as c on c.id = b.child_id
    where c.parent_id = '00000000-0000-4000-8000-0000000a1003'),
  0,
  'Les badges gagnés partent aussi : sinon le parcours rejoué démarrerait déjà récompensé'
);

select is(
  (select count(*)::int from public.notifications
    where parent_id = '00000000-0000-4000-8000-0000000a1003'),
  0,
  'Les notifications du parent partent'
);

select is(
  (select count(*)::int from public.children
    where parent_id = '00000000-0000-4000-8000-0000000a1003'),
  2,
  'Les profils enfants RESTENT : une remise à zéro n''est pas une suppression de compte'
);

select ok(
  public.consent_is_current('00000000-0000-4000-8000-0000000a1003'),
  'Le consentement reste : le testeur n''a pas à le redonner à chaque essai'
);

select ok(
  (select abs(extract(epoch from (
            public.app_now('00000000-0000-4000-8000-0000000a1003') - now()
          ))) < 5),
  'L''heure du compte revient au réel : un décalage oublié expliquerait de faux bogues'
);

-- ================================================ le plafond d'import
select is(
  (select public.app_setting_int('content_import_max_rows', 0)),
  2000,
  'Le plafond d''import est un réglage, à deux mille lignes par défaut'
);

update public.app_settings set value = '2'::jsonb where key = 'content_import_max_rows';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000a1001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.validate_content_import('text',
      '[{"slug":"a"},{"slug":"b"},{"slug":"c"}]'::jsonb)$$,
  'OL051',
  null,
  'Un fichier au-dessus du plafond est refusé DÈS LA VALIDATION : un rapport de dix mille lignes coûte déjà ce qu''on veut éviter'
);

select throws_ok(
  $$select public.import_content('text',
      '[{"slug":"a"},{"slug":"b"},{"slug":"c"}]'::jsonb)$$,
  'OL051',
  null,
  'Et à l''écriture aussi : la borne ne dépend pas du chemin emprunté'
);

select lives_ok(
  $$select public.validate_content_import('text', '[{"slug":"a"},{"slug":"b"}]'::jsonb)$$,
  'Deux lignes passent : la borne refuse ce qui la dépasse, pas l''import lui-même'
);

-- ================================================ un titre vide se RAPPORTE
-- Le défaut corrigé par la phase 4 : un message d'erreur écrit littéralement
-- faisait tomber la validation au lieu de la renseigner. Un titre vide est
-- l'erreur la plus banale d'un import ; elle doit produire une ligne de
-- rapport, pas une erreur.
select is(
  (select (public.validate_content_import('text',
     '[{"slug":"titre-manquant","subject_code":"francais","level_code":"ce2",
        "theme_slug":"nature-et-environnement","title_fr":"","body_fr":""}]'::jsonb)
     ->> 'rejected')::int),
  1,
  'Une ligne au titre vide est RAPPORTÉE comme rejetée, et la validation survit'
);

select ok(
  (select public.validate_content_import('text',
     '[{"slug":"titre-manquant","subject_code":"francais","level_code":"ce2",
        "theme_slug":"nature-et-environnement","title_fr":"","body_fr":""}]'::jsonb)
     #>> '{rows,0,errors}' like '%titre%'),
  'Et le rapport dit laquelle des colonnes manque : « le titre français est vide »'
);

select * from finish();
rollback;
