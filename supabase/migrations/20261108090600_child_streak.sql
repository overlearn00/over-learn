-- LA SÉRIE EN COURS (design v1).
--
-- La maquette affiche une pastille or : « Série : 5 jours ». Le produit savait
-- déjà calculer une série — mais pas celle-là.
--
-- `badge_rule_is_met` cherche la série la PLUS LONGUE jamais atteinte : c'est ce
-- qu'il faut pour décerner un badge, qui ne se retire pas. La pastille, elle,
-- doit montrer la série EN COURS : afficher « 12 jours » à un enfant qui n'a
-- rien fait depuis trois semaines serait un mensonge, et le mensonge le plus
-- démoralisant possible le jour où il s'en aperçoit.
--
-- DEUX DÉCISIONS :
--
--  1. la série tient encore si le dernier jour actif est AUJOURD'HUI ou HIER.
--     Sinon, à minuit, la série d'un enfant qui travaille chaque soir
--     tomberait à zéro jusqu'à son exercice du lendemain — et il verrait sa
--     série « perdue » en ouvrant l'application le matin ;
--
--  2. le jour est celui du FUSEAU DE LA FAMILLE, et l'heure vient d'`app_now` :
--     une famille de test qui avance son horloge doit voir sa série évoluer,
--     c'est tout l'objet du décalage.

create or replace function public.child_streak(p_child_id uuid)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_timezone text;
  v_today date;
  v_last date;
  v_streak integer;
begin
  select c.parent_id, coalesce(p.timezone, 'Europe/Paris')
    into v_parent_id, v_timezone
    from public.children as c
    join public.parents as p on p.id = c.parent_id
   where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  v_today := (public.app_now(v_parent_id) at time zone v_timezone)::date;

  with jours as (
    select distinct (a.answered_at at time zone v_timezone)::date as jour
      from public.attempts as a
     where a.child_id = p_child_id
       and a.answered_at is not null
  ),
  series as (
    select jour,
           -- Jours consécutifs : la différence entre la date et son rang est
           -- constante à l'intérieur d'une même série.
           jour - (row_number() over (order by jour))::integer as groupe
      from jours
  ),
  derniere as (
    select max(jour) as fin, count(*) as longueur
      from series
     group by groupe
     order by max(jour) desc
     limit 1
  )
  select d.fin, d.longueur into v_last, v_streak from derniere as d;

  if v_last is null then
    return 0;
  end if;

  -- La série est vivante si elle touche aujourd'hui ou hier. Au-delà, elle est
  -- finie : on rend zéro, et l'écran n'affiche pas de pastille.
  if v_last < v_today - 1 then
    return 0;
  end if;

  return coalesce(v_streak, 0);
end;
$fn$;

comment on function public.child_streak is
  'Série EN COURS de cet enfant, en jours. Zéro si le dernier jour actif est antérieur à hier. Jour pris sur l''heure applicative et le fuseau de la famille.';

revoke execute on function public.child_streak(uuid) from public, anon;
grant execute on function public.child_streak(uuid) to authenticated;
