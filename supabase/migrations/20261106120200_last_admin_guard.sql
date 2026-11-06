-- On ne peut pas retirer le dernier administrateur.
--
-- Sans ce garde-fou, une erreur de manipulation (ou un admin qui supprime son
-- propre compte) laisse l'organisation sans personne capable de nommer un
-- administrateur : plus aucune écriture sur staff_members n'est autorisée, et
-- la seule issue serait une intervention manuelle en base de production.
--
-- Conséquence assumée : un dernier admin doit d'abord nommer son successeur
-- avant de pouvoir se retirer ou supprimer son compte.

create or replace function public.prevent_last_admin_removal()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin_count integer;
begin
  if old.role <> 'admin' then
    return coalesce(new, old);
  end if;

  -- Un UPDATE qui laisse le rôle admin intact ne retire personne.
  if tg_op = 'UPDATE' and new.role = 'admin' then
    return new;
  end if;

  select count(*) into v_admin_count
    from public.staff_members
   where role = 'admin';

  if v_admin_count <= 1 then
    raise exception
      'Dernier administrateur : nommer un autre administrateur avant de retirer celui-ci.'
      using errcode = 'restrict_violation';
  end if;

  return coalesce(new, old);
end;
$$;

create trigger staff_members_protect_last_admin
  before update or delete on public.staff_members
  for each row execute function public.prevent_last_admin_removal();

comment on function public.prevent_last_admin_removal is
  'Refuse la suppression ou la rétrogradation du dernier administrateur.';
