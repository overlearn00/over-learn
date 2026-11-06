-- Limite du nombre de profils enfants par compte.
--
-- Pourquoi en base et pas dans le formulaire : un formulaire ne protège que le
-- navigateur. L'API REST de Supabase est publique par construction ; sans
-- trigger, une boucle de trois lignes crée dix mille profils dans un compte
-- gratuit. La limite est donc une règle de la base, et le formulaire n'en est
-- que l'affichage.
--
-- La valeur vient de `app_settings` (6 par défaut), modifiable sans migration.
-- Elle s'applique à TOUS les chemins d'écriture, session ou non : contrairement
-- au consentement, elle ne dépend pas de qui écrit.

create or replace function public.children_limit_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_max integer := public.app_setting_int('max_children_per_account', 6);
  v_count integer;
begin
  -- Verrou sur la ligne du parent : deux insertions simultanées ne doivent pas
  -- passer la limite chacune de son côté.
  perform 1 from public.parents where id = new.parent_id for update;

  select count(*) into v_count from public.children where parent_id = new.parent_id;

  if v_count >= v_max then
    raise exception 'Nombre maximal de profils enfants atteint (%).', v_max
      using errcode = 'OL002';
  end if;

  return new;
end;
$fn$;

comment on function public.children_limit_guard is
  'Refuse un profil enfant au-delà de app_settings.max_children_per_account (OL002). Verrouille la ligne parent pour tenir en concurrence.';

create trigger children_limit_guard
  before insert on public.children
  for each row execute function public.children_limit_guard();

revoke execute on function public.children_limit_guard() from public, anon, authenticated;

-- Déplacer un enfant d'un compte à l'autre contournerait la limite : le
-- changement de parent n'est de toute façon pas un geste produit.
create or replace function public.children_parent_is_immutable()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.parent_id is distinct from old.parent_id then
    raise exception 'Le compte propriétaire d''un profil enfant ne change pas.'
      using errcode = 'OL007';
  end if;
  return new;
end;
$fn$;

create trigger children_parent_is_immutable
  before update on public.children
  for each row execute function public.children_parent_is_immutable();

revoke execute on function public.children_parent_is_immutable() from public, anon, authenticated;
