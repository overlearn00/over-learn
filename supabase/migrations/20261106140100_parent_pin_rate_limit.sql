-- Le code parental : changement contrôlé et limitation des essais.
--
-- Contexte : les enfants utilisent la session de leur parent. Le code est donc
-- la SEULE barrière entre un enfant et l'espace parent (suivi, abonnement).
-- Quatre chiffres se devinent à la main si rien ne compte les erreurs.
--
-- Deux ajouts :
--   1. changer le code exige de connaître le code actuel ;
--   2. cinq échecs verrouillent la vérification pendant quinze minutes.
--
-- Le temps utilisé est app_now(parent) : le verrou est donc simulable sur un
-- compte de test, et testable sans attendre un quart d'heure.

create table public.parent_pin_attempts (
  parent_id uuid primary key references public.parents (id) on delete cascade,
  failed_count integer not null default 0,
  last_failed_at timestamptz,
  locked_until timestamptz,
  constraint parent_pin_attempts_failed_count_positive check (failed_count >= 0)
);

comment on table public.parent_pin_attempts is
  'Compteur d''échecs du code parental. Aucun privilège client : seules les fonctions SECURITY DEFINER y écrivent.';

-- RLS activée et AUCUN grant : la table est hors de portée des clients.
alter table public.parent_pin_attempts enable row level security;

create policy parent_pin_attempts_admin_read on public.parent_pin_attempts
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

grant select on public.parent_pin_attempts to authenticated;

-- --------------------------------------------------------------------------
create or replace function public.verify_parent_pin(p_pin text)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_hash text;
  v_now timestamptz;
  v_failed integer := 0;
  v_locked_until timestamptz;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  select pin_hash into v_hash from public.parents where id = v_uid;

  -- Aucun code défini : l'espace parent n'est pas verrouillé.
  if v_hash is null then
    return true;
  end if;

  v_now := public.app_now(v_uid);

  select failed_count, locked_until into v_failed, v_locked_until
    from public.parent_pin_attempts where parent_id = v_uid;

  if v_locked_until is not null and v_locked_until > v_now then
    raise exception 'Trop d''essais. Réessayer plus tard.' using errcode = 'OL001';
  end if;

  -- Verrou expiré : on repart de zéro.
  if v_locked_until is not null then
    v_failed := 0;
  end if;

  if v_hash = extensions.crypt(p_pin, v_hash) then
    delete from public.parent_pin_attempts where parent_id = v_uid;
    return true;
  end if;

  v_failed := coalesce(v_failed, 0) + 1;

  insert into public.parent_pin_attempts (parent_id, failed_count, last_failed_at, locked_until)
  values (
    v_uid,
    v_failed,
    v_now,
    case when v_failed >= 5 then v_now + interval '15 minutes' else null end
  )
  on conflict (parent_id) do update
    set failed_count = excluded.failed_count,
        last_failed_at = excluded.last_failed_at,
        locked_until = excluded.locked_until;

  return false;
end;
$fn$;

comment on function public.verify_parent_pin is
  'Vrai si le code correspond, ou si aucun code n''est défini. Cinq échecs verrouillent quinze minutes (heure applicative).';

-- --------------------------------------------------------------------------
-- Le changement de code exige le code actuel. Sans cela, un enfant qui a la
-- session de son parent remplacerait simplement le code par le sien.
drop function if exists public.set_parent_pin(text);

create or replace function public.set_parent_pin(p_new_pin text, p_current_pin text default null)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_hash text;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  if p_new_pin !~ '^[0-9]{4,6}$' then
    raise exception 'Le code parental doit comporter de 4 à 6 chiffres.'
      using errcode = 'check_violation';
  end if;

  select pin_hash into v_hash from public.parents where id = v_uid;

  if v_hash is not null then
    -- verify_parent_pin lève OL001 si le compte est verrouillé, et compte
    -- cette tentative comme un échec si le code est faux.
    if not public.verify_parent_pin(coalesce(p_current_pin, '')) then
      raise exception 'Code actuel incorrect.' using errcode = 'insufficient_privilege';
    end if;
  end if;

  update public.parents
     set pin_hash = extensions.crypt(p_new_pin, extensions.gen_salt('bf'))
   where id = v_uid;

  delete from public.parent_pin_attempts where parent_id = v_uid;
end;
$fn$;

comment on function public.set_parent_pin is
  'Définit le code parental. Exige le code actuel s''il en existe un, et refuse pendant un verrouillage.';

revoke execute on function public.set_parent_pin(text, text) from public, anon, authenticated;
revoke execute on function public.verify_parent_pin(text) from public, anon, authenticated;
grant execute on function public.set_parent_pin(text, text) to authenticated;
grant execute on function public.verify_parent_pin(text) to authenticated;
