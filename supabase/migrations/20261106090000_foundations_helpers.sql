-- Fondations : extensions, types, fonctions utilitaires.
-- Toute fonction SECURITY DEFINER déclare `set search_path = ''` et qualifie ses
-- noms : sinon un schéma placé en tête du search_path de l'appelant pourrait
-- faire exécuter SA table à notre place.

create extension if not exists pgcrypto with schema extensions;

-- Types fermés : un statut ou un rôle inconnu doit être refusé par la base,
-- pas rattrapé par le code applicatif.
create type public.staff_role as enum ('admin', 'editor', 'tutor', 'support');
create type public.content_status as enum ('draft', 'review', 'published');
create type public.exercise_type as enum ('reformulation', 'comprehension', 'positioning');
create type public.school_cycle as enum ('primaire', 'college', 'lycee');

-- Un champ traduisible doit TOUJOURS avoir sa version française : c'est la
-- langue de repli, donc son absence rendrait le texte inaffichable.
create or replace function public.has_fr(p_value jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_value ? 'fr' and length(btrim(coalesce(p_value ->> 'fr', ''))) > 0
$$;

comment on function public.has_fr is
  'Vrai si le JSONB traduisible contient une valeur française non vide.';

-- Utilisée dans une contrainte CHECK : doit rester IMMUTABLE.
create or replace function public.choices_contain_id(p_choices jsonb, p_id text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1 from jsonb_array_elements(p_choices) as choice
    where choice ->> 'id' = p_id
  )
$$;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- Horodatage technique d'audit, pas une règle métier : now() est correct ici.
  new.updated_at := now();
  return new;
end;
$$;
