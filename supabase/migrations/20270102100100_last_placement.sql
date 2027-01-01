-- LE DERNIER TEST DE POSITIONNEMENT QUE L'ENFANT A VRAIMENT PASSÉ.
--
-- Une série close n'est pas un test passé : l'entretien ferme aussi celle qu'un enfant a
-- ouverte puis laissée sans répondre. Il faut au moins une réponse. Le parent ne lit pas
-- les tentatives (RLS) : la règle vit donc ici, une fois pour les trois clients.
--
-- La marque `abandoned` ne décide de rien : des tests menés au bout la portent.
create or replace function public.last_placement(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_result jsonb;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  select jsonb_build_object('result', s.result, 'ended_at', s.ended_at)
    into v_result
    from public.attempt_sessions as s
   where s.child_id = p_child_id
     and s.kind = 'placement'
     and s.ended_at is not null
     and (
       nullif(s.result ->> 'suggested_level', '') is not null
       or exists (
         select 1 from public.attempts as a
          where a.session_id = s.id and a.outcome = 'answered'
       )
     )
   order by s.ended_at desc
   limit 1;

  return v_result;
end;
$fn$;

comment on function public.last_placement(uuid) is
  'Le dernier test de positionnement clos qui porte au moins une réponse (ou un niveau suggéré), ou null. Réservée au parent de l''enfant.';

revoke execute on function public.last_placement(uuid) from public, anon;
grant execute on function public.last_placement(uuid) to authenticated;
