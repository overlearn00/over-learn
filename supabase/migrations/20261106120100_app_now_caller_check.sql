-- app_now : le décalage n'appartient qu'à son propriétaire.
--
-- Avant, n'importe quel utilisateur connecté pouvait demander
-- app_now('<id d''un compte de test>') et lire une heure décalée qui n'est pas
-- la sienne. Sans conséquence aujourd'hui, mais demain les séries de jours et
-- l'expiration d'abonnement se calculeront là-dessus : une heure empruntée à
-- un autre compte deviendrait une faille de calcul.
--
-- Désormais le décalage ne s'applique que si l'appelant EST le parent concerné,
-- ou s'il est administrateur (pour pouvoir reproduire un bug signalé).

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

  -- Le décalage est personnel : ni un autre parent, ni un visiteur anonyme,
  -- ni un éditeur ne peuvent l'emprunter.
  if auth.uid() is distinct from p_parent_id
     and not public.is_staff(array['admin']::public.staff_role[]) then
    return now();
  end if;

  select p.is_test_account, coalesce(o.offset_seconds, 0)
    into v_is_test, v_offset
    from public.parents as p
    left join public.app_time_offsets as o on o.parent_id = p.id
   where p.id = p_parent_id;

  if not coalesce(v_is_test, false) then
    return now();
  end if;

  return now() + make_interval(secs => coalesce(v_offset, 0));
end;
$$;

comment on function public.app_now is
  'Heure applicative = now() + décalage du compte (comptes de test, et seulement pour leur propriétaire ou un admin). Toute logique métier passe par ici.';

revoke execute on function public.app_now(uuid) from public, anon, authenticated;
grant execute on function public.app_now(uuid) to authenticated;
