-- set_parent_pin : un mauvais code actuel renvoie un statut, plus une exception.
--
-- Défaut corrigé : la fonction levait une exception sur un mauvais code actuel.
-- Une exception annule la transaction, donc aussi l'échec que verify_parent_pin
-- venait d'enregistrer. Le compteur restait à zéro : on pouvait essayer les
-- 10 000 codes par cette fonction sans jamais déclencher le verrou.
--
-- Règle à garder pour ce type de compteur : ce qui doit SURVIVRE à l'appel ne
-- peut pas être suivi d'une exception. On lève seulement quand il n'y a rien à
-- conserver : erreur de saisie, absence de session, verrou déjà actif.
--
-- Le type de retour change : CREATE OR REPLACE ne le permet pas, d'où le DROP.

drop function public.set_parent_pin(text, text);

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
    -- verify_parent_pin lève OL001 si le compte est verrouillé : rien à
    -- conserver dans ce cas. Sinon elle enregistre l'échec, et le RETURN
    -- ci-dessous laisse la transaction se valider.
    if not public.verify_parent_pin(coalesce(p_current_pin, '')) then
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
  'Définit le code parental. Rend ok ou wrong_current_pin : un mauvais code actuel ne lève pas d''exception, pour que l''échec soit conservé. Lève une erreur sur un code mal formé, sans session, ou pendant un verrouillage (OL001).';

revoke execute on function public.set_parent_pin(text, text) from public, anon, authenticated;
grant execute on function public.set_parent_pin(text, text) to authenticated;
