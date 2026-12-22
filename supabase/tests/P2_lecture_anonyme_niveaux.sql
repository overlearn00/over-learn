-- Lot P2 : la lecture anonyme qui maintient la base éveillée.
--
-- `.github/workflows/maintien-base.yml` interroge chaque jour
-- `public.school_levels` par PostgREST, AVEC LA CLÉ PUBLIABLE, donc en tant
-- que `anon`. C'est une vraie requête SQL — c'est tout l'intérêt : un appel de
-- santé ne toucherait pas à Postgres. Mais ce travail tourne désormais contre
-- la base DES FAMILLES (ADR 0091 : une seule base), tous les jours, et son
-- journal est public puisque le dépôt l'est.
--
-- Ces tests tiennent les trois promesses que ce travail fait :
--
--   1. `anon` LIT quelque chose — sans quoi le ping serait vert en dormant ;
--   2. `anon` ne lit QUE les niveaux ouverts — un niveau fermé est une
--      information de pilotage, pas une donnée publique ;
--   3. cette lecture ne peut RIEN rendre de personnel. Deux dents pour cela :
--      la liste EXACTE des colonnes de la table — un `select` de PostgREST
--      rend ce qu'on lui demande, et le jour où quelqu'un ajoute une colonne
--      ici, ce test tombe et oblige à relire le ping —, et l'absence de
--      privilège de `anon` sur les tables de familles, qui prouve que la même
--      clé ne sait pas lire un prénom d'enfant.
--
-- Pourquoi un test et pas une relecture de la migration : la politique
-- `school_levels_read_active` a déjà été élargie une fois (lot N5 a ajouté
-- `school_levels_read_own_child` pour les parents). Une politique de plus qui
-- ouvrirait `anon` passerait en revue sans que personne ne pense au ping.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

-- ------------------------------------------------------------------ fixtures
-- Deux niveaux hors de tout jeu réel : `sort_order` porte un index UNIQUE,
-- d'où des rangs très hauts, et des codes qui ne ressemblent à aucun niveau
-- scolaire français.
insert into public.school_levels (code, label, cycle, sort_order, is_active)
values
  ('p2-ouvert', '{"fr": "Niveau P2 ouvert"}'::jsonb, 'lycee', 9101, true),
  ('p2-ferme', '{"fr": "Niveau P2 fermé"}'::jsonb, 'lycee', 9102, false);

-- ------------------------------------------------- ce que voit un visiteur
-- `set local role anon` ET les claims : PostgREST pose les deux, et la
-- politique `to anon` se décide sur le rôle.
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select ok(
  (select count(*) from public.school_levels) >= 1,
  'Un visiteur sans compte lit au moins un niveau : sans cela, le ping quotidien serait vert en lisant le vide, et l''écran d''inscription d''un parent serait cassé'
);

select is(
  (select count(*)::int from public.school_levels where code = 'p2-ouvert'),
  1,
  'Il voit le niveau OUVERT'
);

select is(
  (select count(*)::int from public.school_levels where code = 'p2-ferme'),
  0,
  'Il ne voit PAS le niveau fermé : ce qui est fermé ne regarde que l''équipe'
);

-- Un visiteur ne fait que lire. L'insertion lève bien 42501 ; la suppression
-- et la mise à jour, elles, sont refusées par le PRIVILÈGE (le `revoke all`
-- de 20261106090500_rls.sql), donc elles lèvent aussi.
select throws_ok(
  $$insert into public.school_levels (code, label, cycle, sort_order)
    values ('p2-pirate', '{"fr": "x"}'::jsonb, 'lycee', 9103)$$,
  '42501',
  null,
  'Et il n''écrit rien : le ping lit, il ne doit jamais pouvoir poser une ligne'
);

select throws_ok(
  $$delete from public.school_levels where code = 'p2-ouvert'$$,
  '42501',
  null,
  'Ni effacer : un `delete` anonyme sur un référentiel casserait tous les écrans'
);

reset role;

-- ------------------------------------------- la forme de ce qui est rendu
-- LA DENT DU LOT. PostgREST rend les colonnes qu'on lui demande, et le ping
-- demande `select=code`. Mais un `select=*` traîne toujours quelque part, et
-- surtout : la raison pour laquelle cette table est SÛRE est qu'elle ne porte
-- rien de personnel. Le jour où une colonne s'ajoute — un commentaire
-- d'équipe, un effectif, une note interne —, cette raison tombe, et il faut
-- relire `maintien-base.yml` AVANT de déployer. D'où une liste exacte, et non
-- un « contient au moins ».
select is(
  (select array_agg(column_name::text order by column_name)
     from information_schema.columns
    where table_schema = 'public' and table_name = 'school_levels'),
  array['code', 'cycle', 'is_active', 'label', 'sort_order'],
  'public.school_levels porte exactement ses cinq colonnes de référentiel. Une colonne de plus, et la lecture anonyme quotidienne du travail « Maintien de la base » la rendrait aussi : relire ce workflow avant de garder la colonne'
);

-- ------------------------------------- et ce que la même clé ne sait pas lire
-- Le ping emploie la clé PUBLIABLE, celle que le site sert à chaque visiteur.
-- Ces trois contrôles disent ce que cette clé ne peut pas faire, et c'est la
-- réponse à « est-ce qu'un ping quotidien touche aux données des familles ».
select ok(
  has_table_privilege('anon', 'public.school_levels', 'SELECT'),
  'La clé publiable sait lire les niveaux scolaires — c''est tout ce dont le ping a besoin'
);

select ok(
  not has_table_privilege('anon', 'public.children', 'SELECT'),
  'Elle ne sait pas lire public.children : aucun prénom d''enfant n''est à portée du ping'
);

select ok(
  not has_table_privilege('anon', 'public.parents', 'SELECT'),
  'Ni public.parents : aucune ligne de compte non plus'
);

select * from finish();
rollback;
