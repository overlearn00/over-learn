-- DESIGN V1 : leçons, pagination, avancement de lecture, exercice du jour.
--
-- Chaque règle est testée en TENTANT de la contourner. L'API REST de Supabase
-- est publique : une règle qui ne tient que dans un formulaire ne protège que
-- le navigateur.
--
-- Ce que ces tests cherchent à casser :
--   * lire une leçon en brouillon ;
--   * écrire un avancement de lecture directement, sans passer par la fonction ;
--   * marquer une ressource « terminée » en déclarant un faux nombre de pages ;
--   * voir l'avancement de l'enfant d'une autre famille ;
--   * publier une leçon vide ;
--   * importer deux sections sans qu'elles forment la même leçon.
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
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a001',
   'authenticated', 'authenticated', 'dv1.parentA@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a002',
   'authenticated', 'authenticated', 'dv1.parentB@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000009a003',
   'authenticated', 'authenticated', 'dv1.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000009a003', 'editor');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-00000009c001', '00000000-0000-4000-8000-00000009a001', 'Awa', 'ce2'),
  ('00000000-0000-4000-8000-00000009c002', '00000000-0000-4000-8000-00000009a002', 'Tom', 'ce2');

insert into public.themes (slug, label, sort_order, status)
values ('dv1-theme', '{"fr":"Thème design v1"}', 950, 'published');

-- Un texte publié en TROIS paragraphes : avec un réglage de page court, il doit
-- donner trois pages. C'est le « Page 1 sur 3 » de la maquette.
insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status)
values
  ('00000000-0000-4000-8000-00000009d001', 'dv1-texte', 'francais', 'ce2', 'dv1-theme',
   '{"fr":"Un texte à lire"}',
   '{"fr":"Premier paragraphe du texte. Il est volontairement long, parce que la longueur de page a un plancher de trois cents caracteres : un paragraphe court ne prouverait rien du decoupage du tout.\n\nDeuxieme paragraphe du texte. Lui aussi depasse la moitie de la page, de sorte que deux paragraphes ne tiennent jamais ensemble et que chaque page en porte donc exactement un seul.\n\nTroisieme paragraphe du texte. Meme longueur et meme raison que les deux premiers : le compte de pages reste previsible, et il devient donc verifiable par un test automatique."}',
   'published');

insert into public.lessons (id, slug, subject_code, level_code, title, content, status) values
  ('00000000-0000-4000-8000-00000009f001', 'dv1-lecon', 'maths', 'ce2',
   '{"fr":"Les fractions"}',
   '{"fr":{"summary":"Ce qu''une fraction veut dire.",
           "sections":[{"heading":"La notion","body":"Une fraction partage un tout.","kind":"notion"},
                       {"heading":"Un exemple","body":"La moitié d''une pizza.","kind":"exemple"}]}}',
   'published'),
  -- En brouillon : elle ne doit sortir ni par la RLS ni par les fonctions.
  ('00000000-0000-4000-8000-00000009f002', 'dv1-lecon-brouillon', 'maths', 'ce2',
   '{"fr":"Brouillon"}',
   '{"fr":{"summary":"Invisible.",
           "sections":[{"heading":"Rien","body":"Rien."}]}}',
   'draft');

-- Un exercice publié par matière, pour que l'exercice du jour ait de quoi
-- choisir et que la rotation soit observable.
insert into public.exercises (
  id, type, subject_code, level_code, content, correct_choice_id, status
) values
  ('00000000-0000-4000-8000-00000009e001', 'reformulation', 'francais', 'ce2',
   '{"fr":{"prompt":"Reformule.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published'),
  ('00000000-0000-4000-8000-00000009e002', 'reformulation', 'maths', 'ce2',
   '{"fr":{"prompt":"Calcule.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
   'a', 'published');

-- Trois paragraphes longs et la page la plus courte autorisée (300 caractères,
-- la borne du réglage) : le découpage doit en faire trois pages. On passe par
-- le RÉGLAGE et non par une valeur en dur, pour prouver qu'il est suivi.
set local role postgres;
update public.app_settings set value = '300' where key = 'reading_page_chars';

-- ========================================== 1. le schéma d'une leçon
select throws_ok(
  $$insert into public.lessons (slug, subject_code, level_code, title, content)
    values ('dv1-sans-section', 'maths', 'ce2', '{"fr":"Sans section"}',
            '{"fr":{"summary":"Vide.","sections":[]}}')$$,
  '23514',
  null,
  'Une leçon sans section est refusée par le schéma : elle s''ouvrirait sur une page blanche'
);

select throws_ok(
  $$insert into public.lessons (slug, subject_code, level_code, title, content)
    values ('dv1-sans-fr', 'maths', 'ce2', '{"fr":"Sans français"}',
            '{"en":{"summary":"English only.","sections":[{"heading":"H","body":"B"}]}}')$$,
  '23514',
  null,
  'Le français est obligatoire : sans lui, la langue de repli n''existe pas'
);

select throws_ok(
  $$insert into public.lessons (slug, subject_code, level_code, title, content)
    values ('dv1-nature-inconnue', 'maths', 'ce2', '{"fr":"Nature inconnue"}',
            '{"fr":{"summary":"S.","sections":[{"heading":"H","body":"B","kind":"remarque"}]}}')$$,
  '23514',
  null,
  'Une nature de section inconnue est refusée : l''écran ne saurait pas quel mot afficher'
);

-- ========================================== 2. publier une leçon
select is(
  public.content_publish_blocker('lesson', jsonb_build_object(
    'title', '{"fr":"Titre"}'::jsonb,
    'content', '{"fr":{"summary":"  ","sections":[{"heading":"H","body":"B"}]}}'::jsonb
  )),
  'résumé français vide : la bibliothèque n''aurait que le titre à montrer',
  'Un résumé réduit à des espaces empêche la publication, et le motif le dit'
);

select is(
  public.content_publish_blocker('lesson', jsonb_build_object(
    'title', '{"fr":"Titre"}'::jsonb,
    'content', '{"fr":{"summary":"Un résumé.","sections":[{"heading":"H","body":" "}]}}'::jsonb
  )),
  'la première section française est vide',
  'Une première section vide empêche la publication : le schéma ne voit pas une espace'
);

select is(
  public.content_publish_blocker('lesson', jsonb_build_object(
    'title', '{"fr":"Titre"}'::jsonb,
    'content', '{"fr":{"summary":"Un résumé.","sections":[{"heading":"H","body":"Du contenu."}]}}'::jsonb
  )),
  null,
  'Une leçon complète est publiable'
);

-- La garde de transition s'applique aux leçons comme au reste.
select throws_ok(
  $$update public.lessons set status = 'archived'
     where id = '00000000-0000-4000-8000-00000009f002'$$,
  'OL030',
  null,
  'Brouillon directement archivé : refusé, comme pour un texte ou un exercice'
);

-- ========================================== 3. ce qu'un client lit
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001', 'role', 'authenticated')::text,
  true
);

-- Compte restreint aux fixtures de ce fichier : le contenu de démonstration
-- du seed publie lui aussi une leçon, et un compte global rendrait ce test
-- dépendant de ce que contient le seed.
select is(
  (select count(*)::int from public.lessons where slug like 'dv1-%'),
  1,
  'Un parent ne lit que la leçon publiée : le brouillon n''existe pas pour lui'
);

select is(
  (select count(*)::int from public.lessons
    where id = '00000000-0000-4000-8000-00000009f002'),
  0,
  'Même en demandant son identifiant, la leçon en brouillon ne rend rien'
);

select throws_ok(
  $$insert into public.lessons (slug, subject_code, level_code, title, content)
    values ('dv1-par-un-parent', 'maths', 'ce2', '{"fr":"Interdit"}',
            '{"fr":{"summary":"S.","sections":[{"heading":"H","body":"B"}]}}')$$,
  '42501',
  null,
  'Un parent n''écrit pas de leçon : l''écriture est réservée à l''équipe éditoriale'
);

-- ========================================== 4. la pagination
select is(
  jsonb_array_length(public.resource_pages('text', '00000000-0000-4000-8000-00000009d001')),
  3,
  'Trois paragraphes longs donnent trois pages : c''est le « Page 1 sur 3 » de la maquette'
);

select is(
  public.resource_pages('text', '00000000-0000-4000-8000-00000009d001') #>> '{0,body}',
  'Premier paragraphe du texte. Il est volontairement long, parce que la longueur de page a un plancher de trois cents caracteres : un paragraphe court ne prouverait rien du decoupage du tout.',
  'La première page porte le premier paragraphe ENTIER : le découpage ne coupe jamais une phrase'
);

select is(
  jsonb_array_length(public.resource_pages('lesson', '00000000-0000-4000-8000-00000009f001')),
  2,
  'Une leçon a autant de pages que de sections : le découpage est celui de l''autrice'
);

select is(
  public.resource_pages('lesson', '00000000-0000-4000-8000-00000009f001') #>> '{1,heading}',
  'Un exemple',
  'Chaque page de leçon porte le titre de sa section'
);

select is(
  jsonb_array_length(public.resource_pages('lesson', '00000000-0000-4000-8000-00000009f002')),
  0,
  'Une leçon en brouillon ne rend aucune page, même à travers une fonction SECURITY DEFINER'
);

-- ========================================== 5. l'avancement
select is(
  (public.record_reading_progress(
     '00000000-0000-4000-8000-00000009c001', 'text',
     '00000000-0000-4000-8000-00000009d001', 1) ->> 'pages_total')::int,
  3,
  'Le nombre de pages vient de la ressource, pas du client'
);

select is(
  (public.record_reading_progress(
     '00000000-0000-4000-8000-00000009c001', 'text',
     '00000000-0000-4000-8000-00000009d001', 3) ->> 'pages_read')::int,
  2,
  'Sauter à la dernière page ne compte que deux pages lues : un compteur simple mentirait'
);

select is(
  (public.record_reading_progress(
     '00000000-0000-4000-8000-00000009c001', 'text',
     '00000000-0000-4000-8000-00000009d001', 3) ->> 'pages_read')::int,
  2,
  'Relire la même page ne la compte pas deux fois'
);

select is(
  (public.record_reading_progress(
     '00000000-0000-4000-8000-00000009c001', 'text',
     '00000000-0000-4000-8000-00000009d001', 2) ->> 'completed')::boolean,
  true,
  'Les trois pages vues : la ressource est terminée'
);

select throws_ok(
  $$select public.record_reading_progress(
      '00000000-0000-4000-8000-00000009c001', 'text',
      '00000000-0000-4000-8000-00000009d001', 99)$$,
  'OL052',
  null,
  'Une page hors de la ressource est refusée : sinon « terminé » s''obtiendrait en une requête'
);

select throws_ok(
  $$select public.record_reading_progress(
      '00000000-0000-4000-8000-00000009c002', 'text',
      '00000000-0000-4000-8000-00000009d001', 1)$$,
  'OL010',
  null,
  'Un parent n''écrit pas l''avancement de l''enfant d''une autre famille'
);

select throws_ok(
  $$select public.record_reading_progress(
      '00000000-0000-4000-8000-00000009c001', 'lesson',
      '00000000-0000-4000-8000-00000009f002', 1)$$,
  'OL034',
  null,
  'On n''avance pas dans une leçon non publiée'
);

select throws_ok(
  $$update public.reading_progress set completed_at = now()
     where child_id = '00000000-0000-4000-8000-00000009c001'$$,
  '42501',
  null,
  'Aucune écriture directe sur l''avancement : la barre doit rester vraie'
);

-- ========================================== 6. le cloisonnement
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a002', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.reading_progress),
  0,
  'L''autre famille ne voit aucun avancement : ni le sien, qui n''existe pas, ni celui d''Awa'
);

select throws_ok(
  $$select public.resume_reading('00000000-0000-4000-8000-00000009c001')$$,
  'OL010',
  null,
  'On ne demande pas « où en est » l''enfant d''une autre famille'
);

select throws_ok(
  $$select * from public.child_library('00000000-0000-4000-8000-00000009c001')$$,
  'OL010',
  null,
  'La bibliothèque est celle d''un enfant du compte appelant, et de personne d''autre'
);

-- ========================================== 7. bibliothèque et reprise
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.child_library('00000000-0000-4000-8000-00000009c001')),
  2,
  'La bibliothèque réunit le texte et la leçon publiés du niveau : une seule liste, comme l''onglet'
);

select is(
  (select count(*)::int from public.child_library(
     '00000000-0000-4000-8000-00000009c001', null, 'lesson')),
  1,
  'Le filtre par type ne rend que les leçons'
);

select is(
  (select completed from public.child_library('00000000-0000-4000-8000-00000009c001')
    where resource_type = 'text'),
  true,
  'La bibliothèque porte l''avancement : le texte lu est marqué terminé'
);

select is(
  (select count(*)::int from public.resume_reading('00000000-0000-4000-8000-00000009c001')),
  0,
  'Une ressource terminée ne revient pas dans « Reprendre » : la reprendre n''avance à rien'
);

select lives_ok(
  $$select public.record_reading_progress(
      '00000000-0000-4000-8000-00000009c001', 'lesson',
      '00000000-0000-4000-8000-00000009f001', 1)$$,
  'Une leçon publiée s''avance comme un texte : le même écran, la même fonction'
);

select is(
  (select resource_type from public.resume_reading('00000000-0000-4000-8000-00000009c001')),
  'lesson',
  'La leçon commencée et non finie est celle que propose « Reprendre une ressource »'
);

-- ========================================== 8. l'exercice du jour
select is(
  (public.daily_exercise('00000000-0000-4000-8000-00000009c001') ->> 'available')::boolean,
  true,
  'Il y a un exercice du jour dès qu''une matière a de quoi jouer'
);

-- Durée annoncée : un réglage, pas une constante. Une question à 120 s doit
-- s'annoncer 2 min, et la preuve doit porter sur une valeur CHANGÉE.
set local role postgres;
update public.app_settings set value = '120' where key = 'daily_exercise_seconds_per_item';
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000009a001', 'role', 'authenticated')::text,
  true
);

select is(
  (public.daily_exercise('00000000-0000-4000-8000-00000009c001') ->> 'minutes')::int,
  2,
  'La durée annoncée suit le réglage : une question à 120 s fait deux minutes'
);

select throws_ok(
  $$select public.daily_exercise('00000000-0000-4000-8000-00000009c002')$$,
  'OL010',
  null,
  'L''exercice du jour est celui d''un enfant du compte appelant'
);

select * from finish();
rollback;
