-- LE CONTENU DE DÉMONSTRATION EMPORTE AUSSI LES LEÇONS.
--
-- `delete_demo_content()` date de la phase 0 : à l'époque, le contenu de
-- démonstration tenait en trois tables (exercices, textes, badges). Les leçons
-- sont arrivées avec la design v1, avec leur colonne `is_demo` — mais la
-- fonction, elle, ne les connaissait pas.
--
-- Conséquence, le jour où le contenu de démonstration est chargé sur un
-- environnement en ligne : le bouton « supprimer le contenu de démonstration »
-- laisse les leçons derrière lui, dans l'onglet « Cours », en face d'une
-- famille réelle. Une fonction qui porte ce nom doit tout emporter, sinon elle
-- vaut moins que rien : elle donne la certitude du propre.
--
-- Le compte rendu gagne donc une ligne `lessons`. L'écran qui l'affiche lit les
-- clés de l'objet JSON une par une ; une clé de plus ne le dérange pas.

create or replace function public.delete_demo_content()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_exercises integer;
  v_texts integer;
  v_lessons integer;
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

  delete from public.lessons where is_demo;
  get diagnostics v_lessons = row_count;

  delete from public.badges where is_demo;
  get diagnostics v_badges = row_count;

  return jsonb_build_object(
    'exercises', v_exercises,
    'texts', v_texts,
    'lessons', v_lessons,
    'badges', v_badges
  );
end;
$fn$;

comment on function public.delete_demo_content is
  'Supprime tout le contenu marqué is_demo (exercices, textes, leçons, badges). Réservé aux administrateurs. Rend le compte par table.';

revoke execute on function public.delete_demo_content() from public, anon, authenticated;
grant execute on function public.delete_demo_content() to authenticated;
