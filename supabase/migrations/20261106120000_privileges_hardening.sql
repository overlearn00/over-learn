-- DURCISSEMENT DES PRIVILÈGES SUR LES FONCTIONS.
--
-- Défaut corrigé ici : Supabase pose, à l'installation, des DEFAULT PRIVILEGES
-- qui accordent EXECUTE à anon et authenticated sur toute fonction créée dans
-- `public`. Ces grants sont EXPLICITES, donc `revoke all ... from public` ne
-- les enlève pas : il ne retire que le privilège implicite accordé à PUBLIC.
--
-- Constat sur la base avant correction :
--   delete_account | postgres=X/postgres anon=X/postgres authenticated=X/postgres
--   app_now        | postgres=X/postgres anon=X/postgres authenticated=X/postgres
--
-- delete_account vérifie l'appelant dans son corps (auth.uid() ou admin), donc
-- un visiteur anonyme se faisait refuser — mais il ne devrait pas même pouvoir
-- appeler la fonction. On ne laisse pas la seule défense dans le corps du code.

-- 1. Couper la source : plus aucun privilège par défaut pour les rôles clients.
--    Toute table, séquence ou fonction créée ensuite naît fermée.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke all on functions from anon, authenticated;

-- 2. Reprendre ce qui a déjà été accordé.
revoke execute on all functions in schema public from public, anon, authenticated;

-- 3. Redonner, une fonction à la fois, au seul rôle qui en a besoin.
--    anon n'obtient RIEN : un visiteur non connecté n'a aucune raison d'exécuter
--    du code applicatif.
grant execute on function public.app_now(uuid) to authenticated;
grant execute on function public.current_staff_role() to authenticated;
grant execute on function public.is_staff(public.staff_role[]) to authenticated;
grant execute on function public.delete_account(uuid) to authenticated;

-- Ces deux-là sont évaluées dans des contraintes CHECK au moment de l'INSERT :
-- sans EXECUTE, un éditeur ne pourrait plus créer de contenu.
grant execute on function public.has_fr(jsonb) to authenticated;
grant execute on function public.choices_contain_id(jsonb, text) to authenticated;

-- Les fonctions de trigger (set_updated_at, handle_new_user,
-- enforce_test_account_offset) ne reçoivent rien : PostgreSQL vérifie le droit
-- d'exécution à la CRÉATION du trigger, pas à son déclenchement.
