-- Lot N5 : ouvrir et fermer un niveau scolaire.
--
-- Ce que ces tests cherchent à casser :
--   * un `tutor`, un `support` ou un parent qui fermerait un niveau —
--     `school_levels_write_staff` ne cite que `admin` et `editor`, et ce test
--     doit ÉCHOUER le jour où cette liste s'élargit ;
--   * un membre d'équipe sans second facteur, qui écrirait quand même ;
--   * un parent qui perdrait le niveau de son propre enfant parce qu'on l'a
--     fermé — le défaut le plus grave du lot, et il vit hors de l'écran livré ;
--   * un parent qui lirait, lui, le niveau fermé de l'enfant d'un AUTRE ;
--   * `children_count_by_level`, qui est `security definer` : elle doit rendre
--     un NOMBRE à l'équipe et rien du tout aux autres — surtout pas un prénom.
--
-- RAPPEL SUR LA FORME DES REFUS, ET SUR CE QUI NE MARCHE PAS.
--
-- Un `update` refusé par la RLS ne lève PAS : la ligne est simplement
-- invisible, et zéro ligne est touchée. Attendre une exception ne prouverait
-- donc rien. Compter les lignes écrites avec `with ... returning` à l'intérieur
-- d'un `select` ne marche pas non plus — Postgres refuse : « WITH clause
-- containing a data-modifying statement must be at the top level » (vu rouge
-- en CI, exécution 48665345099).
--
-- La forme retenue : on TENTE l'écriture dans une instruction à part, puis on
-- RELIT la ligne. Si le refus a eu lieu, elle est inchangée. Et la relecture a
-- des dents : un niveau que la tentative aurait réussi à fermer deviendrait
-- invisible pour l'auteur de la tentative (`school_levels_read_active`), donc
-- la relecture rendrait `null` au lieu de `true`.
--
-- Un `insert` refusé, lui, lève bien 42501.
begin;
create extension if not exists pgtap with schema extensions;

select plan(27);

-- ------------------------------------------------------------------ fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5001',
   'authenticated', 'authenticated', 'n5.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5002',
   'authenticated', 'authenticated', 'n5.editor@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5003',
   'authenticated', 'authenticated', 'n5.tutor@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5004',
   'authenticated', 'authenticated', 'n5.support@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5005',
   'authenticated', 'authenticated', 'n5.famille1@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5006',
   'authenticated', 'authenticated', 'n5.famille2@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000b5001', 'admin'),
  ('00000000-0000-4000-8000-0000000b5002', 'editor'),
  ('00000000-0000-4000-8000-0000000b5003', 'tutor'),
  ('00000000-0000-4000-8000-0000000b5004', 'support');

-- Une enfant en Première : c'est son niveau qu'on va fermer sous elle.
insert into public.children (parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000b5005', 'Fatoumata', '1ere'),
  ('00000000-0000-4000-8000-0000000b5006', 'Mamadou', 'cp');

-- ======================================== admin et editor ouvrent et ferment
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.school_levels set is_active = false where code = 'tle'$$,
  'Un administrateur ferme la Terminale'
);

-- Et il la RELIT fermée : `school_levels_write_staff` est `for all`, donc le
-- droit de lire un niveau fermé vient avec celui de l'écrire. Sans cela,
-- l'écran qui ferme un niveau le perdrait de vue en le fermant.
select is(
  (select is_active from public.school_levels where code = 'tle'),
  false,
  'Et il la relit fermée : l''équipe voit les niveaux fermés, les familles non'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$update public.school_levels set is_active = true where code = 'tle'$$,
  'Un éditeur la rouvre : ouvrir un niveau est du travail éditorial'
);

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'La Terminale est proposée de nouveau'
);

-- ============================================ le second facteur compte aussi
-- Le même administrateur, connecté avec son seul mot de passe. `is_staff()`
-- exige aal2 : la politique ne le reconnaît donc plus.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5001', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

update public.school_levels set is_active = false where code = 'tle';

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'Un administrateur sans second facteur ne ferme aucun niveau'
);

-- ======================================= tutor, support et parent sont dehors
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5003', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

update public.school_levels set is_active = false where code = 'tle';

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'Un tuteur ne ferme aucun niveau'
);

select throws_ok(
  $$insert into public.school_levels (code, label, cycle, sort_order, is_active)
    values ('n5-invente', '{"fr":"Inventé"}', 'lycee', 99, true)$$,
  '42501',
  null,
  'Un tuteur n''ajoute pas de niveau'
);

delete from public.school_levels where code = 'tle';

select is(
  (select count(*)::int from public.school_levels where code = 'tle'),
  1,
  'Un tuteur n''efface aucun niveau'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5004', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

update public.school_levels set is_active = false where code = 'tle';

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'Un compte d''assistance ne ferme aucun niveau'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5005', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

update public.school_levels set is_active = false where code = 'tle';

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'Un parent ne ferme aucun niveau'
);

select throws_ok(
  $$insert into public.school_levels (code, label, cycle, sort_order, is_active)
    values ('n5-parent', '{"fr":"Inventé"}', 'lycee', 98, true)$$,
  '42501',
  null,
  'Ni n''en ajoute un'
);

-- Et après tous ces refus, rien n'a bougé.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select is_active from public.school_levels where code = 'tle'),
  true,
  'Après quatre tentatives refusées, la Terminale est toujours proposée'
);

-- ============================ le niveau d'un enfant survit à sa fermeture
-- On ferme la Première (où une enfant est inscrite) ET la Terminale (où
-- personne ne l'est) : les deux fermetures, pour pouvoir distinguer ce qu'un
-- parent a le droit de lire de ce qu'il n'a pas le droit de lire.
select lives_ok(
  $$update public.school_levels set is_active = false where code in ('1ere', 'tle')$$,
  'Un administrateur ferme la Première et la Terminale'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5005', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select is(
  (select count(*)::int from public.school_levels where code = '1ere'),
  1,
  'Le parent lit toujours le niveau fermé de SON enfant : sa fiche peut donc le montrer, sélectionné'
);

select is(
  (select count(*)::int from public.school_levels where code = 'tle'),
  0,
  'Mais pas l''autre niveau fermé : le droit s''arrête à ses propres enfants'
);

select is(
  (select level_code from public.children where first_name = 'Fatoumata'),
  '1ere',
  'Et son enfant n''a pas changé de niveau : fermer n''est pas déplacer'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5006', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select is(
  (select count(*)::int from public.school_levels where code = '1ere'),
  0,
  'Un autre parent ne lit pas la Première fermée : aucun de ses enfants n''y est'
);

-- ===================================== combien d'enfants, et rien de plus
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5002', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.children_count_by_level()),
  (select count(*)::int from public.school_levels),
  'Un éditeur obtient un compte pour chaque niveau, fermés compris'
);

select is(
  (select children from public.children_count_by_level() where level_code = '1ere'),
  1,
  'Et le compte est juste : une enfant en Première'
);

-- LE POINT DE CETTE FONCTION, en une ligne : `children_select_staff` n'ouvre
-- la lecture des profils qu'à `admin` et `support`. Un éditeur ne lit donc
-- AUCUN enfant — et c'est pour cela que le compte ne peut pas être fait en
-- `security invoker` : il aurait rendu zéro partout, et on aurait fermé un
-- niveau en croyant qu'il ne portait personne.
select is(
  (select count(*)::int from public.children),
  0,
  'Alors qu''il ne lit lui-même aucun profil : il obtient un nombre, jamais un prénom'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5003', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$select * from public.children_count_by_level()$$,
  '42501',
  null,
  'Un tuteur n''obtient pas le compte des enfants par niveau'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5005', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select throws_ok(
  $$select * from public.children_count_by_level()$$,
  '42501',
  null,
  'Un parent non plus : un refus, pas une grille vide'
);

set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select throws_ok(
  $$select * from public.children_count_by_level()$$,
  '42501',
  null,
  'Et un visiteur anonyme ne peut même pas l''appeler'
);

-- ================================== la couverture parle des niveaux fermés
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5001', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.content_coverage() where level_code = '1ere'),
  0,
  'Sans argument, la couverture ignore les niveaux fermés : le tableau de bord ne change pas'
);

select is(
  (select count(*)::int from public.content_coverage(true) where level_code = '1ere') > 0,
  true,
  'Avec p_include_closed, elle les compte : on peut rouvrir un niveau en sachant ce qu''il contient'
);

-- Le drapeau n'est pas une porte : la fonction reste `security invoker`, donc
-- c'est la RLS qui décide de ce qui est compté, et elle n'a pas changé.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5005', 'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select is(
  (select count(*)::int from public.content_coverage(true) where level_code = 'tle'),
  0,
  'Un parent qui passe le drapeau ne voit pas pour autant un niveau fermé qui n''est pas celui de son enfant'
);

select is(
  (select count(*)::int from public.content_coverage(true) where level_code = '1ere') > 0,
  true,
  'Il ne voit que celui de son enfant, et seulement ce qui y est publié'
);

select * from finish();
rollback;
