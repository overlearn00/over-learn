-- Phase 3a : le flux de publication du contenu.
--
-- Ce que ces tests cherchent à casser : publier un exercice incomplet, sauter
-- une étape du flux, archiver sans en avoir le droit, et perdre une version
-- sans pouvoir y revenir.
begin;
create extension if not exists pgtap with schema extensions;

select plan(32);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000006a001',
   'authenticated', 'authenticated', 'p3a.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000006a002',
   'authenticated', 'authenticated', 'p3a.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000006a003',
   'authenticated', 'authenticated', 'p3a.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-00000006a001', 'editor'),
  ('00000000-0000-4000-8000-00000006a002', 'admin');

-- Un thème publié et un thème en brouillon : le second sert à prouver qu'un
-- texte ne se publie pas sous un thème invisible.
insert into public.themes (slug, label, sort_order, status) values
  ('p3a-theme-publie', '{"fr":"Thème publié"}', 900, 'published'),
  ('p3a-theme-brouillon', '{"fr":"Thème en brouillon"}', 910, 'draft');

insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status) values
  ('00000000-0000-4000-8000-00000006d001', 'p3a-texte-brouillon', 'francais', 'ce2',
   'p3a-theme-publie', '{"fr":"Texte en brouillon"}', '{"fr":"Un corps de texte."}', 'draft'),
  ('00000000-0000-4000-8000-00000006d002', 'p3a-texte-publie', 'francais', 'ce2',
   'p3a-theme-publie', '{"fr":"Texte publié"}', '{"fr":"Un autre corps."}', 'published');

insert into public.exercises (
  id, type, subject_code, level_code, text_id, content, correct_choice_id, status
) values
  -- Complet : publiable.
  ('00000000-0000-4000-8000-00000006e001', 'reformulation', 'francais', 'ce2', null,
   '{"fr":{"prompt":"Une consigne.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'draft'),
  -- Explication réduite à une espace : le schéma JSON l'accepte, le produit non.
  ('00000000-0000-4000-8000-00000006e002', 'reformulation', 'francais', 'ce2', null,
   '{"fr":{"prompt":"Une consigne.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":" "}}',
   'a', 'draft'),
  -- Compréhension rattachée à un texte EN BROUILLON.
  ('00000000-0000-4000-8000-00000006e003', 'comprehension', 'francais', 'ce2',
   '00000000-0000-4000-8000-00000006d001',
   '{"fr":{"prompt":"Une question sur le texte.",
           "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
           "explanation":"Parce que a."}}',
   'a', 'draft');

-- ============================================ transitions, en éditeur
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.exercises set status = 'archived'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'OL030',
  null,
  'Brouillon directement archivé : refusé — un statut qui accepte tous les sauts n''est pas un flux'
);

select lives_ok(
  $$update public.exercises set status = 'review'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Brouillon vers relecture : permis'
);

select lives_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Relecture vers publié, par un éditeur : permis'
);

select throws_ok(
  $$update public.exercises set status = 'archived'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'OL032',
  null,
  'Un éditeur n''archive pas : retirer un contenu du produit est plus lourd que le corriger'
);

-- Dépublier vers brouillon reste ouvert : une erreur vue en production se
-- retire tout de suite.
select lives_ok(
  $$update public.exercises set status = 'draft'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Publié vers brouillon : permis, parce que retirer une erreur est urgent'
);

-- Corriger un contenu publié ne passe pas par la garde.
set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.exercises set status = 'published'
 where id = '00000000-0000-4000-8000-00000006e001';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.exercises
       set content = '{"fr":{"prompt":"Une consigne corrigée.",
                             "choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],
                             "explanation":"Parce que a, corrigé."}}'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Corriger une faute dans un exercice publié reste immédiat : le statut ne bouge pas'
);

-- ============================================ ce qui empêche de publier
select throws_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e002'$$,
  'OL031',
  null,
  'Explication réduite à une espace : non publiable — le schéma exige la clé, pas qu''elle dise quelque chose'
);

select throws_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e003'$$,
  'OL031',
  null,
  'Compréhension dont le texte est en brouillon : non publiable — la question porterait sur un texte illisible'
);

select is(
  public.content_publish_check('exercise', '00000000-0000-4000-8000-00000006e003'),
  'le texte rattaché n''est pas publié',
  'Et la raison est dite AVANT le clic, pas découverte au refus'
);

-- Le texte publié d'abord, l'exercice ensuite : le même geste passe.
set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.texts set status = 'published'
 where id = '00000000-0000-4000-8000-00000006d001';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e003'$$,
  'Le texte publié, la compréhension se publie'
);

-- Un texte sous un thème en brouillon serait en ligne et introuvable.
set local role postgres;
select set_config('request.jwt.claims', '', true);
insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status)
values ('00000000-0000-4000-8000-00000006d003', 'p3a-texte-theme-cache', 'francais', 'ce2',
        'p3a-theme-brouillon', '{"fr":"Sous un thème caché"}', '{"fr":"Un corps."}', 'draft');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.texts set status = 'published'
     where id = '00000000-0000-4000-8000-00000006d003'$$,
  'OL031',
  null,
  'Texte sous un thème non publié : refusé — il serait en ligne et introuvable'
);

-- Un titre fait d'espaces n'arrive même pas jusqu'à la garde : `has_fr` le
-- refuse à l'écriture, quel que soit le statut. Le contrôle de publication le
-- vérifie quand même — si cette contrainte de colonne était un jour
-- assouplie, la garde resterait la dernière barrière.
select throws_ok(
  $$update public.texts set status = 'published',
                            title = '{"fr":"   "}'
     where id = '00000000-0000-4000-8000-00000006d001'$$,
  '23514',
  null,
  'Titre fait d''espaces : refusé par la contrainte de colonne, avant même la garde de publication'
);

-- Un badge sans règle afficherait une récompense que personne ne peut gagner.
set local role postgres;
select set_config('request.jwt.claims', '', true);
insert into public.badges (code, label, description, icon_name, status, sort_order)
values ('p3a-badge-sans-regle', '{"fr":"Sans règle"}', '{"fr":"Une description."}',
        'star', 'draft', 900);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.badges set status = 'published' where code = 'p3a-badge-sans-regle'$$,
  'OL031',
  null,
  'Badge sans règle d''attribution : non publiable — ce serait une récompense inatteignable'
);

-- ============================================ archivage, en admin
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.exercises set status = 'archived'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Un administrateur archive'
);

select throws_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'OL030',
  null,
  'Archivé directement republié : refusé — il repasse par le brouillon, donc par une relecture'
);

select lives_ok(
  $$update public.exercises set status = 'draft'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'Archivé vers brouillon : permis'
);

-- ============================================ la relecture obligatoire
set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.app_settings set value = 'true' where key = 'content_review_required';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.exercises set status = 'published'
     where id = '00000000-0000-4000-8000-00000006e001'$$,
  'OL030',
  null,
  'Relecture obligatoire : le passage direct de brouillon à publié se ferme — et c''est un réglage, pas une migration'
);

set local role postgres;
select set_config('request.jwt.claims', '', true);
update public.app_settings set value = 'false' where key = 'content_review_required';

-- ============================================ les réglages tiennent
select throws_ok(
  $$update public.app_settings set value = '["editor"]' where key = 'content_publish_roles'$$,
  '23514',
  null,
  'Retirer "admin" de la liste des publicateurs est refusé : plus personne ne pourrait la rouvrir'
);

select throws_ok(
  $$update public.app_settings set value = '["admin", "stagiaire"]'
     where key = 'content_publish_roles'$$,
  '23514',
  null,
  'Un rôle inconnu dans la liste est refusé'
);

select throws_ok(
  $$update public.app_settings set value = '[]' where key = 'content_archive_roles'$$,
  '23514',
  null,
  'Une liste vide est refusée'
);

select throws_ok(
  $$update public.app_settings set value = '3' where key = 'content_revisions_keep'$$,
  '23514',
  null,
  'Trois révisions gardées : refusé, l''historique deviendrait décoratif'
);

-- ============================================ restaurer une révision
-- Le contenu est réécrit, le STATUT ne l'est pas : revenir au texte de la
-- semaine dernière ne doit pas republier en silence un élément retiré depuis.
set local role postgres;
select set_config('request.jwt.claims', '', true);

update public.texts set body = '{"fr":"Deuxième version."}'
 where id = '00000000-0000-4000-8000-00000006d002';
update public.texts set status = 'draft'
 where id = '00000000-0000-4000-8000-00000006d002';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$select public.restore_content_revision(
      'text', '00000000-0000-4000-8000-00000006d002', 1)$$,
  'Un éditeur restaure la première révision'
);

select is(
  (select body #>> '{fr}' from public.texts
    where id = '00000000-0000-4000-8000-00000006d002'),
  'Un autre corps.',
  'Le corps est revenu à la version d''avant'
);

select is(
  (select status::text from public.texts
    where id = '00000000-0000-4000-8000-00000006d002'),
  'draft',
  'Mais le statut n''a pas bougé : restaurer un contenu ne republie pas en silence'
);

select throws_ok(
  $$select public.restore_content_revision(
      'text', '00000000-0000-4000-8000-00000006d002', 99)$$,
  'OL034',
  null,
  'Une révision qui n''existe pas est refusée, pas ignorée en silence'
);

-- ============================================ ce qui est fermé aux parents
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000006a003', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select public.restore_content_revision(
      'text', '00000000-0000-4000-8000-00000006d002', 1)$$,
  'OL033',
  null,
  'Un parent ne restaure rien : la fonction est exécutable, mais elle vérifie l''appelant'
);

select throws_ok(
  $$select public.content_publish_check('exercise', '00000000-0000-4000-8000-00000006e001')$$,
  'OL033',
  null,
  'Et il ne sonde pas l''état de publication du contenu non publié'
);

select throws_ok(
  $$select public.purge_content_revisions()$$,
  '42501',
  null,
  'La purge est une tâche d''entretien : aucun client ne la déclenche'
);

-- ============================================ la purge garde le compte
set local role postgres;
select set_config('request.jwt.claims', '', true);

update public.app_settings set value = '5' where key = 'content_revisions_keep';

-- Huit modifications de plus : avec les deux déjà faites et la restauration,
-- l'historique dépasse largement cinq révisions.
do $$
begin
  for i in 1..8 loop
    update public.texts set body = jsonb_build_object('fr', 'Version ' || i)
     where id = '00000000-0000-4000-8000-00000006d002';
  end loop;
end;
$$;

select ok(
  (select count(*) from public.content_revisions
    where entity_type = 'text'
      and entity_id = '00000000-0000-4000-8000-00000006d002') > 5,
  'L''historique a bien dépassé la limite avant la purge'
);

select ok(
  public.purge_content_revisions() > 0,
  'La purge supprime les révisions en trop'
);

select is(
  (select count(*)::int from public.content_revisions
    where entity_type = 'text'
      and entity_id = '00000000-0000-4000-8000-00000006d002'),
  5,
  'Et elle en garde exactement cinq : la limite vient du réglage, pas du code'
);

select ok(
  exists (select 1 from public.maintenance_jobs()
           where jobname = 'overlearn-purge-content-revisions' and active),
  'La purge des révisions est programmée : une purge que personne n''appelle n''existe pas'
);

select * from finish();
rollback;
