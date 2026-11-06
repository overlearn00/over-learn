-- LE TEMPS DE L'APPLICATION.
--
-- Pourquoi : séries de jours, badges et expiration d'abonnement ne sont
-- testables qu'en avançant le temps. Sans point d'entrée unique, « vérifier une
-- série de 7 jours » veut dire attendre une semaine ou toucher l'horloge système.
--
-- Règle : la logique métier appelle public.app_now(parent_id), jamais now().
-- Ce fichier est le SEUL endroit du projet où now() est légitime dans un calcul.

create table public.app_time_offsets (
  parent_id uuid primary key references public.parents (id) on delete cascade,
  offset_seconds integer not null default 0,
  updated_at timestamptz not null default now(),
  -- Au plus un an de décalage : au-delà, c'est une erreur de saisie.
  constraint app_time_offsets_bounds check (offset_seconds between -31536000 and 31536000)
);

create trigger app_time_offsets_set_updated_at
  before update on public.app_time_offsets
  for each row execute function public.set_updated_at();

-- Garde-fou en base : un décalage non nul sur un compte réel est refusé, même
-- par un administrateur, même par le service_role.
create or replace function public.enforce_test_account_offset()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_is_test boolean;
begin
  if new.offset_seconds = 0 then
    return new;
  end if;

  select is_test_account into v_is_test from public.parents where id = new.parent_id;

  if not coalesce(v_is_test, false) then
    raise exception
      'Décalage temporel interdit : le compte % n''est pas un compte de test.', new.parent_id
      using errcode = 'check_violation';
  end if;

  return new;
end;
$$;

create trigger app_time_offsets_test_accounts_only
  before insert or update on public.app_time_offsets
  for each row execute function public.enforce_test_account_offset();

-- Heure applicative. Sans parent : l'heure réelle.
create or replace function public.app_now(p_parent_id uuid default null)
returns timestamptz
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_offset integer := 0;
  v_is_test boolean := false;
begin
  if p_parent_id is null then
    return now();
  end if;

  select p.is_test_account, coalesce(o.offset_seconds, 0)
    into v_is_test, v_offset
    from public.parents as p
    left join public.app_time_offsets as o on o.parent_id = p.id
   where p.id = p_parent_id;

  -- Deuxième barrière, en lecture : même si une ligne de décalage traînait sur
  -- un compte repassé en production, elle serait ignorée.
  if not coalesce(v_is_test, false) then
    return now();
  end if;

  return now() + make_interval(secs => coalesce(v_offset, 0));
end;
$$;

comment on function public.app_now is
  'Heure applicative = now() + décalage du compte (comptes de test uniquement). Toute logique métier passe par ici.';
