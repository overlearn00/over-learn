-- Comptes : un parent possède des profils enfants. Les enfants n'ont pas de
-- compte, donc aucune ligne auth.users ne leur correspond.

create table public.parents (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  locale text not null default 'fr' references public.languages (code) on update cascade,
  -- Autorise le décalage temporel (voir app_now). Faux par défaut : un vrai
  -- compte ne doit jamais pouvoir simuler le temps.
  is_test_account boolean not null default false,
  created_at timestamptz not null default now()
);

-- MINIMISATION RGPD : prénom + niveau scolaire, rien d'autre.
-- Pas de nom de famille, pas de date de naissance, pas d'établissement,
-- pas de photo. Ajouter une colonne ici demande une raison écrite.
create table public.children (
  id uuid primary key default extensions.gen_random_uuid(),
  parent_id uuid not null references public.parents (id) on delete cascade,
  first_name text not null,
  level_code text not null references public.school_levels (code) on update cascade,
  created_at timestamptz not null default now(),
  constraint children_first_name_length check (length(btrim(first_name)) between 1 and 60)
);

create index children_parent_id_idx on public.children (parent_id);

create table public.staff_members (
  user_id uuid primary key references auth.users (id) on delete cascade,
  role public.staff_role not null,
  created_at timestamptz not null default now()
);

-- Consentement parental : horodatage + versions acceptées. Conservé même si le
-- texte des CGU change, puisque c'est la version acceptée qui fait foi.
create table public.consents (
  id uuid primary key default extensions.gen_random_uuid(),
  parent_id uuid not null references public.parents (id) on delete cascade,
  child_id uuid references public.children (id) on delete cascade,
  consented_at timestamptz not null default now(),
  terms_version text not null,
  privacy_version text not null,
  constraint consents_versions_not_blank
    check (length(btrim(terms_version)) > 0 and length(btrim(privacy_version)) > 0)
);

create index consents_parent_id_idx on public.consents (parent_id);

-- Création du profil parent à l'inscription. En trigger et non côté Next.js :
-- iOS et Android s'inscriront par le même chemin.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.parents (id) values (new.id)
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Rôle staff de l'appelant. SECURITY DEFINER parce que les politiques RLS de
-- staff_members ne doivent pas être évaluées pour lire… staff_members.
create or replace function public.current_staff_role()
returns public.staff_role
language sql
stable
security definer
set search_path = ''
as $$
  select role from public.staff_members where user_id = auth.uid()
$$;

create or replace function public.is_staff(p_roles public.staff_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.staff_members
    where user_id = auth.uid() and role = any (p_roles)
  )
$$;
