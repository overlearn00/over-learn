-- Réglages numériques de l'application, en base et non dans le code.
--
-- Pourquoi une table : la limite d'enfants par compte est un réglage produit,
-- pas une règle de sécurité. Elle bougera (offre « famille nombreuse », retour
-- d'un parent d'accueil). Écrite dans une constante SQL, chaque changement
-- serait une migration et un déploiement ; écrite ici, c'est un UPDATE que
-- l'administration fera elle-même en phase 3.
--
-- Ce n'est PAS un fourre-tout : seules les valeurs listées dans le trigger de
-- validation sont acceptées. Une clé inconnue est refusée par la base, pour que
-- personne ne fasse passer une règle métier par ici sans l'écrire.

create table public.app_settings (
  key text primary key,
  value jsonb not null,
  description text,
  updated_at timestamptz not null default now()
);

comment on table public.app_settings is
  'Réglages numériques modifiables sans migration. Clés autorisées validées par trigger.';

create trigger app_settings_set_updated_at
  before update on public.app_settings
  for each row execute function public.set_updated_at();

-- -------------------------------------------------------------- validation
-- Une limite à 0 fermerait l'app ; une limite à 10 000 ouvrirait un vecteur
-- d'abus (création massive de profils). La base refuse les deux.
create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.key = 'max_children_per_account' then
    if jsonb_typeof(new.value) <> 'number'
       or (new.value #>> '{}')::numeric <> floor((new.value #>> '{}')::numeric)
       or (new.value #>> '{}')::numeric not between 1 and 12 then
      raise exception 'max_children_per_account doit être un entier entre 1 et 12.'
        using errcode = 'check_violation';
    end if;
  else
    raise exception 'Clé de réglage inconnue : %. L''ajouter demande une migration, pour que la règle soit écrite.', new.key
      using errcode = 'check_violation';
  end if;

  return new;
end;
$fn$;

create trigger app_settings_validate
  before insert or update on public.app_settings
  for each row execute function public.app_settings_validate();

-- ------------------------------------------------------------------ lecture
-- SECURITY DEFINER et sans privilège client : les triggers de règles métier
-- l'appellent, les clients lisent la table (politique ci-dessous).
create or replace function public.app_setting_int(p_key text, p_default integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (select (value #>> '{}')::integer from public.app_settings where key = p_key),
    p_default
  )
$fn$;

comment on function public.app_setting_int is
  'Réglage entier, avec repli si la ligne a été supprimée. Jamais de valeur en dur côté application.';

-- ------------------------------------------------------------------ accès
alter table public.app_settings enable row level security;

grant select on public.app_settings to anon, authenticated;
grant insert, update, delete on public.app_settings to authenticated;

-- Aucune donnée personnelle : la limite d'enfants s'affiche sur l'écran
-- d'ajout d'un profil, avant même qu'il existe un enfant.
create policy app_settings_read_all on public.app_settings
  for select to anon, authenticated using (true);

create policy app_settings_write_admin on public.app_settings
  for all to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

revoke execute on function public.app_setting_int(text, integer) from public, anon, authenticated;
revoke execute on function public.app_settings_validate() from public, anon, authenticated;

-- ------------------------------------------------------------------ valeurs
-- SIX enfants par compte. Pourquoi six : au-delà, ce n'est plus une famille
-- mais une classe, et l'usage change (un enseignant a besoin de groupes, de
-- suivi collectif, d'une facturation différente). Six couvre les fratries
-- réelles, y compris recomposées, et garde une borne contre la création
-- automatisée de profils. Modifiable par l'administration, entre 1 et 12.
insert into public.app_settings (key, value, description) values
  ('max_children_per_account', '6',
   'Nombre maximal de profils enfants par compte parent. Appliqué par trigger sur public.children.');
