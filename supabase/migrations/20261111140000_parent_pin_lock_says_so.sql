-- Le verrou du code parental s'annonce AU MOMENT où il tombe.
--
-- Défaut relevé à la recette manuelle du 11 novembre 2026 (n° 22) : le
-- cinquième essai, celui qui déclenche le blocage, affichait encore « Code
-- incorrect. » tout court. Le parent n'apprenait qu'il était bloqué, et pour
-- combien de temps, qu'en réessayant une sixième fois. Entre les deux, il
-- cherchait son code.
--
-- POURQUOI CE N'EST PAS UNE EXCEPTION. Lever OL001 au cinquième essai serait
-- la façon évidente de le dire — et elle annulerait la transaction, donc
-- l'échec que la fonction vient d'écrire. Le compteur resterait à quatre, le
-- verrou ne tomberait jamais, et on pourrait essayer les 10 000 codes.
-- C'est exactement le défaut corrigé en novembre sur `set_parent_pin`
-- (20261106140200) : ce qui doit SURVIVRE à l'appel ne peut pas être suivi
-- d'une exception.
--
-- La fonction rend donc un STATUT, comme sa voisine :
--   'ok'     — le code correspond, ou aucun code n'est défini ;
--   'wrong'  — code faux, il reste des essais ;
--   'locked' — code faux, et celui-ci était le dernier : la vérification est
--              fermée pour quinze minutes.
--
-- OL001 reste levée dans un seul cas : le verrou était DÉJÀ actif à l'entrée.
-- Là, il n'y a rien à conserver, et l'exception est le bon outil.
--
-- Le type de retour change : CREATE OR REPLACE ne le permet pas, d'où le DROP.
-- `set_parent_pin` appelle cette fonction, donc elle est recréée juste après.

drop function public.set_parent_pin(text, text);
drop function public.verify_parent_pin(text);

create function public.verify_parent_pin(p_pin text)
returns text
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
  -- Cinq essais, quinze minutes : les mêmes valeurs qu'avant, au même
  -- endroit. Les déplacer dans `app_settings` est une autre décision, qui se
  -- prend avec Ibrahima.
  v_max_failed constant integer := 5;
  v_lock_for constant interval := interval '15 minutes';
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  select pin_hash into v_hash from public.parents where id = v_uid;

  -- Aucun code défini : l'espace parent n'est pas verrouillé.
  if v_hash is null then
    return 'ok';
  end if;

  v_now := public.app_now(v_uid);

  select failed_count, locked_until into v_failed, v_locked_until
    from public.parent_pin_attempts where parent_id = v_uid;

  -- Verrou déjà actif : rien à écrire, donc l'exception ne coûte rien.
  if v_locked_until is not null and v_locked_until > v_now then
    raise exception 'Trop d''essais. Réessayer plus tard.' using errcode = 'OL001';
  end if;

  -- Verrou expiré : on repart de zéro.
  if v_locked_until is not null then
    v_failed := 0;
  end if;

  if v_hash = extensions.crypt(p_pin, v_hash) then
    delete from public.parent_pin_attempts where parent_id = v_uid;
    return 'ok';
  end if;

  v_failed := coalesce(v_failed, 0) + 1;

  insert into public.parent_pin_attempts (parent_id, failed_count, last_failed_at, locked_until)
  values (
    v_uid,
    v_failed,
    v_now,
    case when v_failed >= v_max_failed then v_now + v_lock_for else null end
  )
  on conflict (parent_id) do update
    set failed_count = excluded.failed_count,
        last_failed_at = excluded.last_failed_at,
        locked_until = excluded.locked_until;

  -- Le RETURN laisse la transaction se valider : le compteur et le verrou
  -- qu'on vient d'écrire sont bien là quand l'écran affiche le message.
  if v_failed >= v_max_failed then
    return 'locked';
  end if;

  return 'wrong';
end;
$fn$;

comment on function public.verify_parent_pin is
  'Rend ok, wrong ou locked. « locked » est renvoyé par l''essai QUI verrouille, pour que l''écran le dise tout de suite. Lève OL001 quand le verrou était déjà actif.';

revoke execute on function public.verify_parent_pin(text) from public, anon, authenticated;
grant execute on function public.verify_parent_pin(text) to authenticated;

-- --------------------------------------------------------------------------
-- `set_parent_pin` relaie le même statut : changer son code en se trompant
-- cinq fois verrouille aussi, et doit le dire aussi.

create function public.set_parent_pin(p_new_pin text, p_current_pin text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_hash text;
  v_status text;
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
    -- verify_parent_pin lève OL001 si le compte était déjà verrouillé : rien à
    -- conserver dans ce cas. Sinon elle enregistre l'échec, et le RETURN
    -- ci-dessous laisse la transaction se valider.
    v_status := public.verify_parent_pin(coalesce(p_current_pin, ''));
    if v_status = 'locked' then
      return 'locked';
    end if;
    if v_status <> 'ok' then
      return 'wrong_current_pin';
    end if;
  end if;

  update public.parents
     set pin_hash = extensions.crypt(p_new_pin, extensions.gen_salt('bf'))
   where id = v_uid;

  delete from public.parent_pin_attempts where parent_id = v_uid;

  return 'ok';
end;
$fn$;

comment on function public.set_parent_pin is
  'Définit le code parental. Rend ok, wrong_current_pin ou locked : un mauvais code actuel ne lève pas d''exception, pour que l''échec soit conservé. Lève une erreur sur un code mal formé, sans session, ou pendant un verrouillage déjà actif (OL001).';

revoke execute on function public.set_parent_pin(text, text) from public, anon, authenticated;
grant execute on function public.set_parent_pin(text, text) to authenticated;
