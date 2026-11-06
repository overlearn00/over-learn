-- Retirer tout le contenu de démonstration, d'un seul geste.
--
-- Pourquoi une fonction et non un script : le jour de l'ouverture aux vraies
-- familles, personne ne doit avoir à se souvenir de la liste des tables.

create or replace function public.delete_demo_content()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_exercises integer;
  v_texts integer;
  v_badges integer;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Seul un administrateur peut supprimer le contenu de démonstration.'
      using errcode = 'insufficient_privilege';
  end if;

  -- Les exercices d'abord : supprimer un texte emporterait ses exercices en
  -- cascade, et le compte rendu serait faux.
  delete from public.exercises where is_demo;
  get diagnostics v_exercises = row_count;

  delete from public.texts where is_demo;
  get diagnostics v_texts = row_count;

  delete from public.badges where is_demo;
  get diagnostics v_badges = row_count;

  return jsonb_build_object(
    'exercises', v_exercises,
    'texts', v_texts,
    'badges', v_badges
  );
end;
$fn$;

comment on function public.delete_demo_content is
  'Supprime tout le contenu marqué is_demo. Réservé aux administrateurs. Rend le compte par table.';

revoke execute on function public.delete_demo_content() from public, anon, authenticated;
grant execute on function public.delete_demo_content() to authenticated;
