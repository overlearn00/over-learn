-- Couverture RLS : aucune table de `public` ne doit échapper à la règle.
-- Ce test est volontairement générique : il attrapera la table que quelqu'un
-- ajoutera dans six mois en oubliant `enable row level security`.
begin;
create extension if not exists pgtap with schema extensions;

select plan(3);

select is(
  (select count(*)::int
     from pg_catalog.pg_class c
     join pg_catalog.pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity = false),
  0,
  'Toutes les tables de public ont la RLS activée'
);

select is(
  (select count(*)::int from pg_catalog.pg_policies where schemaname = 'public') > 0,
  true,
  'Au moins une politique RLS est définie sur public'
);

-- Toute fonction SECURITY DEFINER doit fixer son search_path.
select is(
  (select count(*)::int
     from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and not exists (
        select 1 from unnest(coalesce(p.proconfig, array[]::text[])) as cfg
        where cfg like 'search_path=%'
      )),
  0,
  'Toute fonction SECURITY DEFINER fixe son search_path'
);

select * from finish();
rollback;
