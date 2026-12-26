-- Phase 3b : pilotage par l'administration.
--
-- Ce que ces tests cherchent à casser : modifier un texte d'interface sans en
-- avoir le droit, perdre l'ancienne valeur d'un libellé, réécrire des CGU déjà
-- acceptées, et publier une pièce d'avatar que personne ne pourra voir.
begin;
create extension if not exists pgtap with schema extensions;

select plan(35);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000007a001',
   'authenticated', 'authenticated', 'p3b.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000007a002',
   'authenticated', 'authenticated', 'p3b.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000007a003',
   'authenticated', 'authenticated', 'p3b.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000007a001', 'editor'),
  ('00000000-0000-4000-8000-00000007a002', 'admin');

insert into public.ui_strings (key, lang, value, context) values
  ('p3b.essai', 'fr', 'Valeur de départ', 'Fixture de test');

-- ====================================== les réglages se décrivent eux-mêmes
-- Sans cette colonne, l'écran de réglages recopierait les bornes du SQL et
-- divergerait au premier changement.
select is(
  (select count(*)::int from public.app_settings where editor is null),
  0,
  'Chaque réglage porte la description de son champ : un réglage sans elle serait invisible dans l''écran'
);

select is(
  (select editor ->> 'kind' from public.app_settings where key = 'attempts_max_tries_per_item'),
  'int',
  'La nature du champ est lisible'
);

select is(
  (select (editor ->> 'max')::int from public.app_settings where key = 'attempts_max_tries_per_item'),
  5,
  'Et sa borne haute est la même que celle du trigger'
);

-- La clé du prix Stripe n'est plus un réglage : elle vit sur chaque formule
-- (`plans.stripe_lookup_key`, contrôlée par une contrainte de format). Un
-- réglage restant aurait laissé croire qu'on change le prix ici.
select is(
  (select count(*)::int from public.app_settings where key = 'subscription_price_lookup_key'),
  0,
  'La clé de tarif Stripe n''est plus un réglage : elle appartient à chaque formule'
);

-- La DESCRIPTION du champ n'est pas à la portée d'un client, même admin :
-- l'ouvrir permettrait de s'inventer des bornes plus larges que le trigger.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.app_settings set editor = '{"kind":"int","min":1,"max":9999}'
     where key = 'attempts_max_tries_per_item'$$,
  '42501',
  null,
  'Un administrateur règle les valeurs, pas la description du champ : sinon il contournerait les bornes à l''écran'
);

select lives_ok(
  $$update public.app_settings set value = '3' where key = 'attempts_max_tries_per_item'$$,
  'Mais il règle bien la valeur'
);

select throws_ok(
  $$update public.app_settings set value = '9' where key = 'attempts_max_tries_per_item'$$,
  '23514',
  null,
  'Et la borne tient : neuf essais sont refusés par la base, pas seulement par l''écran'
);

-- ----------------------------- l'adresse de contact, nature `email`
-- Elle finit derrière `mailto:` sur une page publique : la base refuse tout ce
-- qui y ajouterait un destinataire, et accepte le vide (« ne rien afficher »).
select is(
  (select editor ->> 'kind' from public.app_settings where key = 'support_email'),
  'email',
  'L''adresse de contact est un réglage, avec sa nature'
);

select lives_ok(
  $$update public.app_settings set value = '"aide+site@overlearn.test"' where key = 'support_email'$$,
  'Un administrateur change l''adresse de contact'
);

select throws_ok(
  $$update public.app_settings set value = '"pas une adresse"' where key = 'support_email'$$,
  '23514', null,
  'Une phrase n''est pas une adresse'
);

select throws_ok(
  $$update public.app_settings set value = '"aide@overlearn.test?bcc=autre@overlearn.test"' where key = 'support_email'$$,
  '23514', null,
  'Une adresse qui ajoute un destinataire est refusée'
);

select throws_ok(
  $$update public.app_settings set value = '12' where key = 'support_email'$$,
  '23514', null,
  'Un nombre n''est pas une adresse'
);

set local role anon;
select is(
  (select value #>> '{}' from public.app_settings where key = 'support_email'),
  'aide+site@overlearn.test',
  'Un visiteur sans compte lit l''adresse de contact'
);

select throws_ok(
  $$update public.app_settings set value = '""' where key = 'support_email'$$,
  '42501', null,
  'Mais il ne la change pas'
);
set local role authenticated;

select lives_ok(
  $$update public.app_settings set value = '""' where key = 'support_email'$$,
  'Vide est accepté : le site n''affiche alors aucun contact'
);

-- ====================================== les textes d'interface
-- L'éditeur corrige.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.ui_strings set value = 'Valeur corrigée' where key = 'p3b.essai' and lang = 'fr'$$,
  'Un éditeur corrige un texte d''interface : c''est toute la promesse de la phase 3'
);

select is(
  (select previous_value from public.ui_string_revisions
    where key = 'p3b.essai' and lang = 'fr' and revision = 1),
  'Valeur de départ',
  'L''ancienne valeur est gardée : une correction maladroite sur un libellé se voit par tous les enfants'
);

-- Une écriture qui ne change rien n'enregistre pas de révision : sinon
-- l'historique se remplirait de lignes identiques au premier ré-enregistrement.
select lives_ok(
  $$update public.ui_strings set value = 'Valeur corrigée' where key = 'p3b.essai' and lang = 'fr'$$,
  'Réenregistrer la même valeur est permis'
);

select is(
  (select count(*)::int from public.ui_string_revisions where key = 'p3b.essai'),
  1,
  'Mais n''ajoute pas de révision : l''historique ne se remplit pas de doublons'
);

select throws_ok(
  $$update public.ui_strings set value = '   ' where key = 'p3b.essai' and lang = 'fr'$$,
  '23514',
  null,
  'Un libellé fait d''espaces est refusé : le bouton existerait, muet'
);

-- Un parent, lui, n'y touche pas.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a003', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Un UPDATE qu'une politique RLS écarte ne LÈVE PAS : il ne touche simplement
-- aucune ligne. C'est donc l'absence d'effet qu'il faut vérifier, et non une
-- exception — un test qui attendrait 42501 passerait pour la mauvaise raison
-- le jour où un privilège serait ouvert par erreur.
update public.ui_strings set value = 'Pirate' where key = 'p3b.essai' and lang = 'fr';

select is(
  (select value from public.ui_strings where key = 'p3b.essai' and lang = 'fr'),
  'Valeur corrigée',
  'Un parent ne modifie aucun texte de l''interface : son écriture ne touche aucune ligne'
);

select is(
  (select count(*)::int from public.ui_string_revisions),
  0,
  'Et il ne lit pas l''historique des textes'
);

-- Le rôle autorisé est un RÉGLAGE : on le resserre à l'administration et
-- l'éditeur perd le droit, sans migration.
set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.app_settings set value = '["admin"]' where key = 'ui_strings_edit_roles';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.ui_strings set value = 'Encore une' where key = 'p3b.essai' and lang = 'fr'$$,
  'OL036',
  null,
  'Réglage resserré : l''éditeur ne modifie plus les textes — et c''est un UPDATE, pas un déploiement'
);

set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.app_settings set value = '["admin", "editor"]' where key = 'ui_strings_edit_roles';

select throws_ok(
  $$update public.app_settings set value = '["editor"]' where key = 'ui_strings_edit_roles'$$,
  '23514',
  null,
  'Retirer "admin" de la liste est refusé : plus personne ne pourrait rouvrir le droit'
);

-- Les traductions manquantes se voient.
select ok(
  exists (select 1 from public.ui_strings_missing('en') where key = 'p3b.essai'),
  'Une clé sans traduction anglaise apparaît dans les manquantes'
);

select ok(
  not exists (select 1 from public.ui_strings_missing('fr')),
  'Et rien ne manque en français : c''est la langue de référence'
);

-- ====================================== les textes légaux sont figés
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

insert into public.legal_documents (id, doc_type, version, title, body) values
  ('00000000-0000-4000-8000-00000007d001', 'terms', 'cgu-test-2026',
   '{"fr":"CGU de test"}', '{"fr":"Corps de test."}');

select lives_ok(
  $$update public.legal_documents set body = '{"fr":"Corps relu."}'
     where id = '00000000-0000-4000-8000-00000007d001'$$,
  'Non publiée, une version se corrige librement : c''est la relecture'
);

select isnt(
  (select public.publish_legal_document('00000000-0000-4000-8000-00000007d001')),
  null,
  'L''administration publie la version'
);

select throws_ok(
  $$update public.legal_documents set body = '{"fr":"Réécriture après coup."}'
     where id = '00000000-0000-4000-8000-00000007d001'$$,
  'OL037',
  null,
  'Publiée, elle est FIGÉE : un consentement désigne cette version, la réécrire viderait la trace de sens'
);

select throws_ok(
  $$update public.legal_documents set published_at = null
     where id = '00000000-0000-4000-8000-00000007d001'$$,
  'OL037',
  null,
  'Et elle ne se dépublie pas'
);

select throws_ok(
  $$select public.publish_legal_document('00000000-0000-4000-8000-00000007d001')$$,
  'OL034',
  null,
  'Publier deux fois est refusé, pas ignoré en silence'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

insert into public.legal_documents (id, doc_type, version, title, body)
select '00000000-0000-4000-8000-00000007d002', 'privacy', 'conf-test-2026',
       '{"fr":"Confidentialité de test"}', '{"fr":"Corps."}'
 where false;

select throws_ok(
  $$select public.publish_legal_document('00000000-0000-4000-8000-00000007d001')$$,
  'OL032',
  null,
  'Un éditeur corrige des exercices ; il n''engage pas l''entreprise'
);

-- ====================================== les pièces d'avatar suivent le flux
set local role postgres;
select set_config('request.jwt.claims', '', true);

insert into public.badges (code, label, description, icon_name, status, sort_order, rule) values
  ('p3b-badge-brouillon', '{"fr":"Badge en brouillon"}', '{"fr":"Une description."}',
   'star', 'draft', 900, '{"type":"streak_days","count":2}');

insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, status)
values ('p3b-piece', 'hair', '{"fr":"Pièce de test"}', 'hair-curly',
        'p3b-badge-brouillon', 'draft');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000007a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.avatar_items set status = 'published' where key = 'p3b-piece'$$,
  'OL031',
  null,
  'Une pièce débloquée par un badge non publié est inatteignable : la publication est refusée'
);

select is(
  public.content_publish_check('avatar_item', 'p3b-piece'),
  'le badge qui la débloque n''est pas publié',
  'Et le motif est dit avant le clic'
);

select throws_ok(
  $$update public.avatar_items set status = 'archived' where key = 'p3b-piece'$$,
  'OL030',
  null,
  'La garde de statut couvre aussi les pièces d''avatar, oubliées en phase 3a'
);

select * from finish();
rollback;
