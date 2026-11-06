-- Code parental oublié : réinitialisation après une connexion RÉCENTE.
--
-- Le problème : le code protège l'espace parent d'un enfant qui a le téléphone
-- en main. S'il suffisait d'être connecté pour le remplacer, l'enfant — qui est
-- justement dans la session de son parent — le remplacerait lui-même. C'est le
-- défaut déjà corrigé dans set_parent_pin (changer exige le code actuel).
--
-- La sortie de secours doit donc demander quelque chose que l'enfant n'a pas :
-- le MOT DE PASSE du compte. On ne le vérifie pas nous-mêmes — ce serait
-- recopier le travail de GoTrue — on exige que la connexion par mot de passe
-- ait moins de cinq minutes. L'information est dans le jeton lui-même (`amr`,
-- la liste des moyens d'authentification avec leur horodatage), donc
-- infalsifiable côté client : le jeton est signé par Supabase.
--
-- Heure utilisée : app_now(parent). Sur un compte de test, avancer l'heure rend
-- la connexion « vieille » et permet de vérifier le refus sans attendre cinq
-- minutes. Le sens du décalage joue en faveur de la sécurité : avancer l'heure
-- resserre la fenêtre, elle ne l'ouvre pas.

create or replace function public.auth_login_age_seconds()
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_claims jsonb;
  v_ts numeric;
begin
  if v_uid is null then
    return null;
  end if;

  begin
    v_claims := current_setting('request.jwt.claims', true)::jsonb;
  exception
    when others then
      return null;
  end;

  if v_claims is null then
    return null;
  end if;

  -- `amr` : [{"method":"password","timestamp":1762400000}, ...]. On ne retient
  -- que les moyens qui prouvent la possession du compte. Une simple rotation de
  -- jeton de rafraîchissement n'y figure pas : elle ne rajeunit donc rien.
  select max((entry ->> 'timestamp')::numeric)
    into v_ts
    from jsonb_array_elements(coalesce(v_claims -> 'amr', '[]'::jsonb)) as entry
   where entry ->> 'method' in ('password', 'otp', 'magiclink', 'recovery', 'email/signup');

  -- Jeton sans `amr` (cas de certains flux) : on retombe sur l'émission du
  -- jeton, plus prudent que de rendre « frais » par défaut.
  if v_ts is null then
    v_ts := (v_claims ->> 'iat')::numeric;
  end if;

  if v_ts is null then
    return null;
  end if;

  return greatest(
    0,
    floor(extract(epoch from public.app_now(v_uid)) - v_ts)
  )::integer;
end;
$fn$;

comment on function public.auth_login_age_seconds is
  'Âge en secondes de la dernière authentification par mot de passe (claim amr du jeton). Nul si inconnu : l''appelant doit alors refuser.';

revoke execute on function public.auth_login_age_seconds() from public, anon, authenticated;
grant execute on function public.auth_login_age_seconds() to authenticated;

-- --------------------------------------------------------------------------
-- Fenêtre de fraîcheur, en un seul endroit : la réinitialisation du code et la
-- suppression du compte doivent exiger exactement la même chose.
create or replace function public.require_fresh_login(p_max_age_seconds integer default 300)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_age integer := public.auth_login_age_seconds();
begin
  if v_age is null or v_age > p_max_age_seconds then
    raise exception 'Reconnexion requise : cette action demande une connexion de moins de % secondes.', p_max_age_seconds
      using errcode = 'OL004';
  end if;
end;
$fn$;

revoke execute on function public.require_fresh_login(integer) from public, anon, authenticated;

-- --------------------------------------------------------------------------
create or replace function public.reset_parent_pin(p_new_pin text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  if p_new_pin !~ '^[0-9]{4,6}$' then
    raise exception 'Le code parental doit comporter de 4 à 6 chiffres.'
      using errcode = 'check_violation';
  end if;

  -- Lève OL004 si la connexion est trop ancienne. Ici une exception est
  -- correcte : il n'y a rien à conserver, aucun compteur n'a bougé. C'est
  -- l'inverse de set_parent_pin, où l'échec devait survivre à l'appel.
  perform public.require_fresh_login(300);

  update public.parents
     set pin_hash = extensions.crypt(p_new_pin, extensions.gen_salt('bf'))
   where id = v_uid;

  -- Le verrou de quinze minutes tombe : la preuve apportée (le mot de passe)
  -- est plus forte que le code qu'il remplace.
  delete from public.parent_pin_attempts where parent_id = v_uid;

  return 'ok';
end;
$fn$;

comment on function public.reset_parent_pin is
  'Remplace le code parental sans connaître l''ancien, à condition que la connexion par mot de passe ait moins de 5 minutes (OL004 sinon).';

revoke execute on function public.reset_parent_pin(text) from public, anon, authenticated;
grant execute on function public.reset_parent_pin(text) to authenticated;

-- --------------------------------------------------------------------------
-- État du verrou, pour l'écran : « code défini ? », « verrouillé jusqu'à ? ».
-- Jamais le haché, jamais le nombre exact d'essais restants côté anonyme.
create or replace function public.parent_pin_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_has_pin boolean;
  v_failed integer;
  v_locked_until timestamptz;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  select pin_hash is not null into v_has_pin from public.parents where id = v_uid;

  select failed_count, locked_until
    into v_failed, v_locked_until
    from public.parent_pin_attempts
   where parent_id = v_uid;

  if v_locked_until is not null and v_locked_until <= public.app_now(v_uid) then
    v_locked_until := null;
    v_failed := 0;
  end if;

  return jsonb_build_object(
    'has_pin', coalesce(v_has_pin, false),
    'failed_count', coalesce(v_failed, 0),
    'locked_until', v_locked_until,
    'login_age_seconds', public.auth_login_age_seconds()
  );
end;
$fn$;

comment on function public.parent_pin_state is
  'État du code parental pour l''interface : défini ou non, verrou en cours, âge de la connexion. Jamais le haché.';

revoke execute on function public.parent_pin_state() from public, anon, authenticated;
grant execute on function public.parent_pin_state() to authenticated;
