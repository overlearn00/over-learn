-- Historique des modifications de contenu.
--
-- Aïda corrigera des exercices en production, sans relecture par un
-- développeur. Sans historique, une erreur de manipulation est irrattrapable
-- et personne ne peut dire ce que disait la version précédente.

create table public.content_revisions (
  id uuid primary key default extensions.gen_random_uuid(),
  entity_type text not null,
  entity_id uuid not null,
  revision integer not null,
  -- Photo de la ligne AVANT modification.
  snapshot jsonb not null,
  changed_by uuid references auth.users (id) on delete set null,
  changed_at timestamptz not null default now(),
  constraint content_revisions_entity_type_known
    check (entity_type in ('exercise', 'text')),
  constraint content_revisions_unique_revision
    unique (entity_type, entity_id, revision)
);

create index content_revisions_entity_idx
  on public.content_revisions (entity_type, entity_id, revision desc);

create or replace function public.record_content_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_entity_type text;
  v_next integer;
begin
  v_entity_type := case tg_table_name
                     when 'exercises' then 'exercise'
                     when 'texts' then 'text'
                     else tg_table_name
                   end;

  select coalesce(max(revision), 0) + 1 into v_next
    from public.content_revisions
   where entity_type = v_entity_type and entity_id = old.id;

  insert into public.content_revisions (entity_type, entity_id, revision, snapshot, changed_by)
  values (v_entity_type, old.id, v_next, to_jsonb(old), auth.uid());

  return new;
end;
$fn$;

create trigger exercises_record_revision
  after update on public.exercises
  for each row execute function public.record_content_revision();

create trigger texts_record_revision
  after update on public.texts
  for each row execute function public.record_content_revision();

-- RLS : lecture réservée à l'équipe éditoriale. Aucune écriture directe n'est
-- accordée : seul le trigger écrit, et il le fait en SECURITY DEFINER.
alter table public.content_revisions enable row level security;

grant select on public.content_revisions to authenticated;

create policy content_revisions_read_staff on public.content_revisions
  for select to authenticated
  using (public.is_staff(array['admin', 'editor']::public.staff_role[]));

revoke execute on function public.record_content_revision() from public, anon, authenticated;
