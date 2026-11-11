-- EXPORTER, CORRIGER, RÉIMPORTER : L'ALLER-RETOUR TIENT.
--
-- Recette manuelle du 11 novembre 2026, n° 6 à 8. L'écran promettait depuis la
-- phase 3d qu'on pouvait exporter, corriger dans un tableur et réimporter.
-- L'import ne savait que CRÉER : un texte se heurtait à son identifiant, une
-- leçon aussi, et un exercice — qui n'avait aucune clé — se dédoublait en
-- silence.
--
-- Ce que ces tests cherchent à casser :
--   * écraser du contenu sans que personne ne l'ait demandé ;
--   * republier ou dépublier un élément en le mettant à jour ;
--   * laisser entrer une leçon amputée d'une section refusée ;
--   * dédoubler un exercice réimporté.
begin;
create extension if not exists pgtap with schema extensions;

select plan(11);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b9a01',
   'authenticated', 'authenticated', 'import.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000b9a01', 'editor');

insert into public.themes (slug, label, status) values
  ('b9-theme', '{"fr":"Thème B9"}', 'published');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b9a01',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

-- --- Premier import : création ------------------------------------------
select is(
  (public.import_content('text', $json$[
     {"slug":"b9-texte","subject_code":"francais","level_code":"ce2",
      "theme_slug":"b9-theme","title_fr":"Premier titre","body_fr":"Premier corps."}
   ]$json$::jsonb) ->> 'created')::int,
  1,
  'Un texte neuf est créé'
);

-- On le publie : la mise à jour ne devra pas y toucher.
reset role;
update public.texts set status = 'published' where slug = 'b9-texte';
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000b9a01',
    'role', 'authenticated',
    'aal', 'aal2'
  )::text,
  true
);

-- --- Réimport SANS la case : refusé, et c'est la protection --------------
select is(
  (public.import_content('text', $json$[
     {"slug":"b9-texte","subject_code":"francais","level_code":"ce2",
      "theme_slug":"b9-theme","title_fr":"Second titre","body_fr":"Second corps."}
   ]$json$::jsonb) ->> 'created')::int,
  0,
  'Le même fichier réimporté sans rien cocher n''écrase rien'
);

select is(
  (select title ->> 'fr' from public.texts where slug = 'b9-texte'),
  'Premier titre',
  'Le texte est intact : c''est le fichier de la semaine dernière qui est refusé'
);

-- --- Réimport AVEC la case : mise à jour ---------------------------------
select is(
  (public.import_content('text', $json$[
     {"slug":"b9-texte","subject_code":"francais","level_code":"ce2",
      "theme_slug":"b9-theme","title_fr":"Second titre","body_fr":"Second corps."}
   ]$json$::jsonb, true) ->> 'updated')::int,
  1,
  'Avec « mettre à jour l''existant », la ligne remplace le texte'
);

select is(
  (select title ->> 'fr' from public.texts where slug = 'b9-texte'),
  'Second titre',
  'Et le titre est bien celui du fichier'
);

-- LE STATUT NE BOUGE PAS. Corriger une faute de frappe ne dépublie pas.
select is(
  (select status::text from public.texts where slug = 'b9-texte'),
  'published',
  'Un texte publié reste publié après une mise à jour'
);

-- --- L'exercice et sa clé -------------------------------------------------
select is(
  (public.import_content('exercise', $json$[
     {"code":"b9-ex","type":"reformulation","subject_code":"francais","level_code":"ce2",
      "text_slug":"","prompt_fr":"Consigne une.","choice_1":"Bonne","choice_2":"Autre",
      "choice_3":"","choice_4":"","correct":"1","explanation_fr":"Parce que la premiere."}
   ]$json$::jsonb) ->> 'created')::int,
  1,
  'Un exercice avec un code est créé'
);

select is(
  (public.import_content('exercise', $json$[
     {"code":"b9-ex","type":"reformulation","subject_code":"francais","level_code":"ce2",
      "text_slug":"","prompt_fr":"Consigne corrigee.","choice_1":"Bonne","choice_2":"Autre",
      "choice_3":"","choice_4":"","correct":"2","explanation_fr":"Parce que la premiere."}
   ]$json$::jsonb, true) ->> 'updated')::int,
  1,
  'Réimporté avec son code, il est mis à jour et non dédoublé'
);

select is(
  (select count(*)::int from public.exercises where code = 'b9-ex'),
  1,
  'Un seul exercice porte ce code : plus de doublon silencieux'
);

-- La bonne réponse SUIT la correction, et elle est relisible par l'équipe
-- sous la forme que l'import attend.
select is(
  (public.staff_exercise_answers() ->> (
     select id::text from public.exercises where code = 'b9-ex'
   ))::int,
  2,
  'La colonne « correct » de l''export rend le RANG, et il a suivi la correction'
);

-- --- Une leçon entre tout entière, ou pas du tout -------------------------
select is(
  (public.import_content('lesson', $json$[
     {"slug":"b9-lecon","subject_code":"maths","level_code":"ce2","title_fr":"Une lecon",
      "summary_fr":"Un resume.","section_heading_fr":"Section une",
      "section_body_fr":"Corps une.","section_kind":"notion"},
     {"slug":"b9-lecon","subject_code":"maths","level_code":"ce2","title_fr":"Une lecon",
      "summary_fr":"Un resume.","section_heading_fr":"",
      "section_body_fr":"Corps deux.","section_kind":"notion"}
   ]$json$::jsonb) ->> 'created')::int,
  0,
  'Une leçon dont une section est refusée n''entre pas du tout, même amputée'
);

select * from finish();
rollback;
