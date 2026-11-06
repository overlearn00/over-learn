-- SÉCURITÉ : RLS sur CHAQUE table, deny par défaut.
--
-- Deux verrous superposés :
--  1. les PRIVILÈGES (grant/revoke) : qui peut tenter une opération ;
--  2. les POLITIQUES RLS : sur quelles lignes.
-- On retire d'abord tout, puis on redonne ligne par ligne. Une table ajoutée
-- plus tard sans politique est donc inaccessible, et non ouverte par défaut.

alter table public.languages        enable row level security;
alter table public.school_levels    enable row level security;
alter table public.subjects         enable row level security;
alter table public.ui_strings       enable row level security;
alter table public.parents          enable row level security;
alter table public.children         enable row level security;
alter table public.staff_members    enable row level security;
alter table public.consents         enable row level security;
alter table public.texts            enable row level security;
alter table public.exercises        enable row level security;
alter table public.badges           enable row level security;
alter table public.app_time_offsets enable row level security;

revoke all on all tables in schema public from anon, authenticated;

-- ---------------------------------------------------------------- référentiels
-- Lisibles sans compte (la landing page en a besoin), mais seulement s'ils sont actifs.
grant select on public.languages, public.school_levels, public.subjects to anon, authenticated;
grant insert, update, delete on public.languages, public.school_levels, public.subjects to authenticated;

create policy languages_read_active on public.languages
  for select to anon, authenticated using (is_active);
create policy languages_write_staff on public.languages
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy school_levels_read_active on public.school_levels
  for select to anon, authenticated using (is_active);
create policy school_levels_write_staff on public.school_levels
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy subjects_read_active on public.subjects
  for select to anon, authenticated using (is_active);
create policy subjects_write_staff on public.subjects
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ------------------------------------------------------------------ ui_strings
-- Les textes d'interface sont publics par nature : ils s'affichent avant toute
-- connexion. Ils ne contiennent aucune donnée personnelle.
grant select on public.ui_strings to anon, authenticated;
grant insert, update, delete on public.ui_strings to authenticated;

create policy ui_strings_read_all on public.ui_strings
  for select to anon, authenticated using (true);
create policy ui_strings_write_staff on public.ui_strings
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- --------------------------------------------------------------------- parents
-- Un parent ne peut modifier QUE son nom affiché et sa langue : is_test_account
-- décide du droit de simuler le temps, il ne doit pas être à sa portée.
grant select on public.parents to authenticated;
grant update (display_name, locale) on public.parents to authenticated;

create policy parents_select_self on public.parents
  for select to authenticated using (id = auth.uid());
create policy parents_update_self on public.parents
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy parents_select_staff on public.parents
  for select to authenticated
  using (public.is_staff(array['admin', 'support']::public.staff_role[]));

-- -------------------------------------------------------------------- children
grant select, insert, update, delete on public.children to authenticated;

create policy children_owner_all on public.children
  for all to authenticated
  using (parent_id = auth.uid())
  with check (parent_id = auth.uid());
create policy children_select_staff on public.children
  for select to authenticated
  using (public.is_staff(array['admin', 'support']::public.staff_role[]));

-- -------------------------------------------------------------------- consents
-- Un consentement est une trace : on l'ajoute et on le lit, on ne le modifie
-- jamais. Aucun privilège UPDATE/DELETE n'est accordé.
grant select, insert on public.consents to authenticated;

create policy consents_insert_self on public.consents
  for insert to authenticated with check (parent_id = auth.uid());
create policy consents_select_self on public.consents
  for select to authenticated using (parent_id = auth.uid());
create policy consents_select_staff on public.consents
  for select to authenticated
  using (public.is_staff(array['admin', 'support']::public.staff_role[]));

-- --------------------------------------------------------------- staff_members
-- Aucune politique n'autorise un utilisateur à s'attribuer un rôle :
-- seul un admin écrit dans cette table.
grant select, insert, update, delete on public.staff_members to authenticated;

create policy staff_select_self on public.staff_members
  for select to authenticated using (user_id = auth.uid());
create policy staff_admin_all on public.staff_members
  for all to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

-- ---------------------------------------------------------------------- contenu
-- Les clients ne voient que `published`. `draft` et `review` restent à l'équipe.
grant select on public.texts, public.exercises, public.badges to anon, authenticated;
grant insert, update, delete on public.texts, public.exercises, public.badges to authenticated;

create policy texts_read_published on public.texts
  for select to anon, authenticated using (status = 'published');
create policy texts_write_staff on public.texts
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy exercises_read_published on public.exercises
  for select to anon, authenticated using (status = 'published');
create policy exercises_write_staff on public.exercises
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

create policy badges_read_published on public.badges
  for select to anon, authenticated using (status = 'published');
create policy badges_write_staff on public.badges
  for all to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor']::public.staff_role[]));

-- ------------------------------------------------------- décalages temporels
-- Un parent voit son décalage (pour comprendre ce qu'il observe) mais ne
-- l'écrit pas. Seul un admin le règle, et uniquement sur un compte de test
-- (garde-fou en trigger, côté base).
grant select on public.app_time_offsets to authenticated;
grant insert, update, delete on public.app_time_offsets to authenticated;

create policy app_time_offsets_select_self on public.app_time_offsets
  for select to authenticated using (parent_id = auth.uid());
create policy app_time_offsets_admin_all on public.app_time_offsets
  for all to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

-- ------------------------------------------------------------------- fonctions
revoke all on function public.app_now(uuid) from public;
revoke all on function public.current_staff_role() from public;
revoke all on function public.is_staff(public.staff_role[]) from public;

grant execute on function public.app_now(uuid) to authenticated;
grant execute on function public.current_staff_role() to authenticated;
grant execute on function public.is_staff(public.staff_role[]) to authenticated, anon;
