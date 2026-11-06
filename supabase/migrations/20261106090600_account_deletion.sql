-- RGPD : droit à l'effacement. Suppression complète du compte parent et de tout
-- ce qui en dépend, en une fonction, parce que les trois clients (web, iOS,
-- Android) doivent appeler exactement le même chemin.

-- Trace de suppression SANS donnée personnelle : ni e-mail, ni identifiant du
-- compte supprimé, ni prénom d'enfant. On garde seulement de quoi prouver que
-- la demande a été honorée et compter les suppressions.
create table public.account_deletion_events (
  id uuid primary key default extensions.gen_random_uuid(),
  occurred_at timestamptz not null default now(),
  children_count integer not null,
  deleted_by text not null,
  constraint account_deletion_events_children_count_positive check (children_count >= 0)
);

alter table public.account_deletion_events enable row level security;

grant select on public.account_deletion_events to authenticated;

create policy account_deletion_events_admin_read on public.account_deletion_events
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

create or replace function public.delete_account(p_parent_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_children_count integer;
  v_actor text;
begin
  -- Seul le parent lui-même, ou un administrateur, peut déclencher la suppression.
  if auth.uid() = p_parent_id then
    v_actor := 'parent';
  elsif public.is_staff(array['admin']::public.staff_role[]) then
    v_actor := 'admin';
  else
    raise exception 'Suppression de compte non autorisée.' using errcode = 'insufficient_privilege';
  end if;

  if not exists (select 1 from public.parents where id = p_parent_id) then
    raise exception 'Compte parent introuvable.' using errcode = 'no_data_found';
  end if;

  select count(*) into v_children_count from public.children where parent_id = p_parent_id;

  insert into public.account_deletion_events (children_count, deleted_by)
  values (v_children_count, v_actor);

  -- Une seule suppression : auth.users cascade vers parents, qui cascade vers
  -- children, consents et app_time_offsets. Rien à oublier manuellement.
  delete from auth.users where id = p_parent_id;
end;
$$;

comment on function public.delete_account is
  'Supprime le compte parent et toutes ses données (RGPD). Appelable par le parent ou un admin.';

revoke all on function public.delete_account(uuid) from public;
grant execute on function public.delete_account(uuid) to authenticated;
