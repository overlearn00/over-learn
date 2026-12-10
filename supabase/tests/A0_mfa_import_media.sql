-- Phase 3d : second facteur, import en masse, images.
--
-- Ce que ces tests cherchent à casser : agir en tant qu'équipe avec un simple
-- mot de passe, importer des lignes fausses, sonder l'état de publication du
-- contenu, et lire une image en brouillon.
--
-- POURQUOI LES AUTRES FICHIERS DE TESTS ONT CHANGÉ. `is_staff()` exige
-- désormais `aal2`. Les sessions de test qui ne portaient que `sub` et `role`
-- étaient donc traitées comme des sessions à mot de passe seul, et tous les
-- tests d'équipe tombaient. Chaque claim de test porte maintenant
-- `'aal', 'aal2'` — c'est le niveau qu'une session d'équipe a réellement en
-- production, et l'ancien jeu de claims ne décrivait plus rien de vrai.
begin;
create extension if not exists pgtap with schema extensions;

select plan(38);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a001',
   'authenticated', 'authenticated', 'p3d.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a002',
   'authenticated', 'authenticated', 'p3d.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a003',
   'authenticated', 'authenticated', 'p3d.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000009a001', 'editor'),
  ('00000000-0000-4000-8000-00000009a002', 'admin');

insert into public.themes (slug, label, sort_order, status) values
  ('p3d-theme', '{"fr":"Thème de la phase 3d"}', 950, 'published');

insert into public.media (id, path, mime_type, byte_size, alt, status) values
  ('00000000-0000-4000-8000-00000009f001', 'image-brouillon.jpg', 'image/jpeg', 1024,
   '{"fr":"Une image en brouillon"}', 'draft'),
  ('00000000-0000-4000-8000-00000009f002', 'image-publiee.jpg', 'image/jpeg', 2048,
   '{"fr":"Une image publiée"}', 'published');

-- ================================================ aal1 : rien n'est permis
-- Un membre d'équipe connecté avec son seul mot de passe. Le rôle est bien là,
-- en base ; c'est le niveau d'assurance qui manque.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a002',
                    'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

-- Le niveau est lu par `account_state()` et non par `auth_assurance_level()` :
-- cette dernière n'est exécutable par aucun client, et c'est volontaire — la
-- liste blanche des fonctions ouvertes à `anon` est vide depuis la phase 0.
select is(
  (select public.account_state() ->> 'aal'),
  'aal1',
  'Le niveau d''assurance est lu dans le jeton et rapporté à l''application'
);

select ok(
  not public.is_staff(array['admin']::public.staff_role[]),
  'Un administrateur en aal1 n''est PAS reconnu comme équipe : un mot de passe réutilisé ne doit pas ouvrir le contenu que lisent des enfants'
);

select is(
  (select public.account_state() ->> 'staff_role'),
  'admin',
  'Son rôle lui est quand même rapporté : sans cela, l''écran le renverrait vers son espace parent sans jamais lui proposer d''inscrire un facteur'
);

select is(
  (select (public.account_state() ->> 'staff_needs_mfa')::boolean),
  true,
  'Et l''état du compte dit explicitement qu''il manque un second facteur'
);

-- Les écritures : refusées par la RLS, donc sans effet plutôt qu'en erreur.
insert into public.themes (slug, label, sort_order)
select 'p3d-vol', '{"fr":"Volé"}', 999
 where false;

select throws_ok(
  $$insert into public.themes (slug, label, sort_order)
    values ('p3d-aal1', '{"fr":"Écrit en aal1"}', 998)$$,
  '42501',
  null,
  'Il n''écrit aucun contenu'
);

select is(
  (select count(*)::int from public.texts where status <> 'published'),
  0,
  'Il ne voit aucun brouillon : la RLS ne lui rend que le contenu publié, comme à un parent'
);

-- `staff_list()` est exécutable par tout compte connecté, et c'est sa clause
-- WHERE qui filtre : en aal1 elle ne rend donc AUCUNE ligne, sans lever. Ce
-- silence est ce qu'il faut vérifier — attendre une exception passerait pour
-- la mauvaise raison.
select is(
  (select count(*)::int from public.staff_list()),
  0,
  'Il ne liste pas l''équipe : la fonction ne lui rend aucune ligne'
);

select is(
  (select count(*)::int from public.admin_audit_log),
  0,
  'Il ne lit pas le journal d''audit'
);

select throws_ok(
  $$select public.find_family('p3d.parent@overlearn.test')$$,
  'OL033',
  null,
  'Il n''ouvre aucun dossier famille'
);

select throws_ok(
  $$select public.grant_staff_role('p3d.parent@overlearn.test', 'editor')$$,
  'OL032',
  null,
  'Il ne nomme personne'
);

select throws_ok(
  $$select public.content_publish_check('media', '00000000-0000-4000-8000-00000009f001')$$,
  'OL033',
  null,
  'Il ne sonde pas l''état de publication du contenu'
);

select throws_ok(
  $$select public.validate_content_import('text', '[]'::jsonb)$$,
  'OL033',
  null,
  'Il ne valide aucun import'
);

select throws_ok(
  $$select public.import_content('text', '[]'::jsonb)$$,
  'OL033',
  null,
  'Et il n''importe rien'
);

-- Le même compte, second facteur franchi : tout redevient possible.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a002',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select ok(
  public.is_staff(array['admin']::public.staff_role[]),
  'Le MÊME compte, en aal2, est reconnu : c''est bien le niveau d''assurance qui décide, pas autre chose'
);

select is(
  (select (public.account_state() ->> 'staff_needs_mfa')::boolean),
  false,
  'Et l''état du compte ne demande plus de second facteur'
);

-- Un jeton sans `aal` du tout : on suppose le niveau le plus BAS.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a002', 'role', 'authenticated')::text,
  true
);

select ok(
  not public.is_staff(array['admin']::public.staff_role[]),
  'Un jeton sans niveau d''assurance est traité comme aal1 : une valeur manquante n''ouvre jamais une porte'
);

-- ================================================ le contrôle est interne
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a003',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.content_publish_blocker('text', '{"theme_slug":"p3d-theme"}'::jsonb)$$,
  '42501',
  null,
  'content_publish_blocker n''est plus exécutable par un client : en lui passant un faux JSON, un parent sondait quels thèmes sont publiés'
);

-- ================================================ l'import, ligne par ligne
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  public.content_import_columns('text'),
  array['slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'],
  'Les colonnes attendues viennent de la base : le modèle téléchargé et la validation ne peuvent pas diverger'
);

-- Trois lignes : une bonne, une avec un niveau inexistant, et un doublon
-- d'identifiant DANS le fichier.
select is(
  (public.validate_content_import('text', $json$[
     {"slug":"p3d-bon","subject_code":"francais","level_code":"ce2",
      "theme_slug":"p3d-theme","title_fr":"Un titre","body_fr":"Un corps."},
     {"slug":"p3d-mauvais","subject_code":"francais","level_code":"cm5",
      "theme_slug":"p3d-theme","title_fr":"Un titre","body_fr":"Un corps."},
     {"slug":"p3d-bon","subject_code":"francais","level_code":"ce2",
      "theme_slug":"p3d-theme","title_fr":"Un titre","body_fr":"Un corps."}
   ]$json$::jsonb) ->> 'valid')::int,
  1,
  'Une seule ligne sur trois est prête'
);

select is(
  (public.validate_content_import('text', $json$[
     {"slug":"p3d-bon","subject_code":"francais","level_code":"cm5",
      "theme_slug":"p3d-theme","title_fr":"Un titre","body_fr":"Un corps."}
   ]$json$::jsonb) #>> '{rows,0,line}')::int,
  2,
  'Le rapport numérote les lignes comme le tableur : la première ligne de données est la 2, après l''en-tête'
);

select ok(
  (public.validate_content_import('text', $json$[
     {"slug":"p3d-bon","subject_code":"francais","level_code":"cm5",
      "theme_slug":"p3d-theme","title_fr":"Un titre","body_fr":"Un corps."}
   ]$json$::jsonb) #>> '{rows,0,errors}') like '%cm5%',
  'Et il nomme ce qui ne va pas, en français : « le niveau cm5 n''existe pas »'
);

select is(
  (select count(*)::int from public.texts where slug like 'p3d-%'),
  0,
  'La validation n''a RIEN écrit : c''est tout l''intérêt d''un rapport avant l''import'
);

-- L'import n'écrit que les lignes valides, et les rend toutes en brouillon.
select is(
  (public.import_content('text', $json$[
     {"slug":"p3d-importe","subject_code":"francais","level_code":"ce2",
      "theme_slug":"p3d-theme","title_fr":"Importé","body_fr":"Un corps importé."},
     {"slug":"p3d-refuse","subject_code":"francais","level_code":"cm5",
      "theme_slug":"p3d-theme","title_fr":"Refusé","body_fr":"Un corps."}
   ]$json$::jsonb) ->> 'imported')::int,
  1,
  'L''import écrit la ligne valide et laisse l''autre'
);

select is(
  (select status::text from public.texts where slug = 'p3d-importe'),
  'draft',
  'En BROUILLON : importer n''est pas publier'
);

select is(
  (select count(*)::int from public.texts where slug = 'p3d-refuse'),
  0,
  'Et la ligne fausse n''a pas été écrite à moitié'
);

-- Relu en `postgres` : la lecture du journal est réservée à `admin`, et c'est
-- un éditeur qui vient d'importer.
set local role postgres;
select set_config('request.jwt.claims', '', true);

select ok(
  exists (select 1 from public.admin_audit_log where action = 'content_imported'),
  'L''import est inscrit au journal'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Un exercice importé : les propositions vides sont retirées, et la bonne
-- réponse SUIT le décalage.
select is(
  (public.import_content('exercise', $json$[
     {"type":"reformulation","subject_code":"francais","level_code":"ce2","text_slug":"",
      "prompt_fr":"Une consigne.","choice_1":"Premier","choice_2":"",
      "choice_3":"Troisième","choice_4":"","correct":"3",
      "explanation_fr":"Parce que le troisième."}
   ]$json$::jsonb) ->> 'imported')::int,
  1,
  'Un exercice avec un trou au milieu des propositions s''importe'
);

select is(
  (select jsonb_array_length(content -> 'fr' -> 'choices')
     from public.exercises
    where content #>> '{fr,prompt}' = 'Une consigne.'),
  2,
  'Les propositions vides sont retirées : deux propositions, pas quatre'
);

select is(
  public.staff_exercise_answer(
    (select id from public.exercises where content #>> '{fr,prompt}' = 'Une consigne.')
  ),
  'b',
  'Et la bonne réponse a suivi le décalage : la troisième proposition est devenue la deuxième, donc « b »'
);

select throws_ok(
  $$select public.validate_content_import('chansons', '[]'::jsonb)$$,
  'OL035',
  null,
  'Un type d''import inconnu est refusé'
);

-- ================================================ les images
--
-- LE COMPTE EST BORNÉ AUX DEUX FICHES DE CE FICHIER, et il a fallu une CI
-- rouge pour l'écrire. Ces deux assertions comptaient TOUTE la table : elles
-- supposaient que `public.media` ne contienne jamais que leurs propres
-- fixtures. La migration `20261211030000` a posé trois images de
-- démonstration, et les deux comptes sont passés à 5 et 4 — alors que rien de
-- ce que ces épreuves vérifient n'avait bougé. Ce qui est vérifié ici, c'est
-- que l'équipe voit le BROUILLON et qu'un parent ne le voit pas ; le nombre de
-- lignes du catalogue n'y est pour rien.
select is(
  (select count(*)::int from public.media
    where id in ('00000000-0000-4000-8000-00000009f001'::uuid,
                 '00000000-0000-4000-8000-00000009f002'::uuid)),
  2,
  'L''équipe voit les images, brouillons compris'
);

select is(
  public.content_publish_check('media', '00000000-0000-4000-8000-00000009f001'),
  null,
  'Une image avec sa description est publiable'
);

set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.media set alt = '{"fr":"x"}' where id = '00000000-0000-4000-8000-00000009f001';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Le texte de remplacement est obligatoire pour publier : sans lui, l'image
-- n'existe pas pour un enfant qui utilise un lecteur d'écran. Une chaîne
-- d'espaces est refusée par la contrainte de colonne, avant la garde.
select throws_ok(
  $$update public.media set alt = '{"fr":"   "}'
     where id = '00000000-0000-4000-8000-00000009f001'$$,
  '23514',
  null,
  'Une description faite d''espaces est refusée à l''écriture'
);

-- Un texte ne se publie pas si son image est en brouillon.
set local role postgres;
select set_config('request.jwt.claims', '', true);

insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status, media_id)
values ('00000000-0000-4000-8000-00000009d001', 'p3d-texte-illustre', 'francais', 'ce2',
        'p3d-theme', '{"fr":"Texte illustré"}', '{"fr":"Un corps."}', 'draft',
        '00000000-0000-4000-8000-00000009f001');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.texts set status = 'published'
     where id = '00000000-0000-4000-8000-00000009d001'$$,
  'OL031',
  null,
  'Texte dont l''image est en brouillon : non publiable — il resterait un trou à la place de l''illustration'
);

select is(
  public.content_publish_check('text', '00000000-0000-4000-8000-00000009d001'),
  'l''image d''illustration n''est pas publiée',
  'Et le motif est dit avant le clic'
);

-- Un parent ne voit que les images publiées.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a003',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.media
    where id in ('00000000-0000-4000-8000-00000009f001'::uuid,
                 '00000000-0000-4000-8000-00000009f002'::uuid)),
  1,
  'Un parent ne voit que l''image publiée : le brouillon reste invisible, même par son identifiant'
);

select throws_ok(
  $$insert into public.media (path, mime_type, byte_size, alt)
    values ('pirate.jpg', 'image/jpeg', 10, '{"fr":"Pirate"}')$$,
  '42501',
  null,
  'Et il ne dépose aucune fiche d''image'
);

-- La garde de statut couvre les images comme le reste.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.media set status = 'archived'
     where id = '00000000-0000-4000-8000-00000009f002'$$,
  'OL032',
  null,
  'Un éditeur n''archive pas une image, comme il n''archive pas un exercice'
);

select * from finish();
rollback;
