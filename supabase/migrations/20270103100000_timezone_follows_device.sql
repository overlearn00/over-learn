-- LE FUSEAU DE LA FAMILLE SUIT L'APPAREIL (ADR 0100).
--
-- `parents.timezone` décide de ce qu'est « aujourd'hui » : série, badges de jours, exercice
-- du jour, message de l'avatar, heures calmes, publication programmée. Rien ne l'écrivait :
-- toutes les familles vivaient à l'heure de Paris. En Guadeloupe, une réponse à 19 h 30
-- comptait pour le lendemain, et trois jours de suite en faisaient un.
--
-- L'appareil connaît le bon fuseau, sans rien demander à personne. Il le dit à l'ouverture
-- du compte, quand il diffère : les comptes existants se corrigent seuls.
--
-- La colonne reste fermée à l'écriture directe. Cette fonction ne touche que le compte
-- appelant, et ne refuse jamais : un fuseau illisible ne doit pas empêcher d'entrer.

create function public.remember_device_timezone(p_timezone text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid := auth.uid();
  v_current text;
begin
  select timezone into v_current from public.parents where id = v_parent_id;

  if not found then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;

  -- Un fuseau de LIEU s'écrit « Région/Ville ». UTC, GMT et leurs variantes ne disent pas
  -- où l'on est : c'est ce que rend un navigateur qui masque son fuseau. Firefox, lui, se dit
  -- à Reykjavik quand il masque (Mozilla, bug 1835987) : même heure qu'UTC toute l'année. Le
  -- fuseau déjà connu vaut mieux que tous ceux-là.
  if p_timezone is null
     or p_timezone = v_current
     or length(p_timezone) > 64
     or p_timezone !~ '^[A-Z][A-Za-z]+/'
     or p_timezone like 'Etc/%'
     or p_timezone = 'Atlantic/Reykjavik'
     or not public.is_known_timezone(p_timezone) then
    return v_current;
  end if;

  update public.parents set timezone = p_timezone where id = v_parent_id;
  return p_timezone;
end;
$fn$;

comment on function public.remember_device_timezone is
  'Retient le fuseau de l''appareil pour le compte appelant, et rend celui qui est gardé. Un nom inconnu, ou qui masque le lieu (UTC), est ignoré sans erreur.';

revoke execute on function public.remember_device_timezone(text) from public, anon, authenticated;
grant execute on function public.remember_device_timezone(text) to authenticated;
