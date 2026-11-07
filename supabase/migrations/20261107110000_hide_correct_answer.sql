-- LA BONNE RÉPONSE N'EST PLUS LISIBLE PAR UN CLIENT.
--
-- Défaut relevé à l'audit de la phase 2 : `exercises.correct_choice_id` était
-- lisible par tout visiteur authentifié, et même anonyme. Un enfant curieux —
-- ou n'importe qui avec l'URL de l'API REST et la clé publiable — lisait la
-- réponse avant de répondre. Toute la mesure des tentatives s'effondrait avec,
-- et les badges avec elle.
--
-- Le code applicatif ne lisait jamais cette colonne : la justesse est tranchée
-- par `record_attempt`, qui est SECURITY DEFINER et lit donc sans restriction.
-- La retirer ne casse rien côté produit.
--
-- Privilèges au niveau COLONNE, et non une politique RLS : une politique
-- filtre des lignes, pas des colonnes. Pour cacher une colonne, il faut
-- retirer le privilège.

revoke select on public.exercises from anon, authenticated;

grant select (
  id, type, subject_code, level_code, text_id, content, schema_version,
  status, is_demo, publish_at, created_by, created_at, updated_at
) on public.exercises to anon, authenticated;

-- ------------------------------------------------- et pour l'équipe éditoriale
-- Un privilège de colonne s'applique à un RÔLE, pas à une ligne : retirer la
-- colonne à `authenticated` la retire aussi aux éditeurs, qui en auront besoin
-- dans l'administration de la phase 3. Ils la liront par cette fonction, qui
-- vérifie leur rôle.
create or replace function public.staff_exercise_answer(p_exercise_id uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'insufficient_privilege';
  end if;

  return (select correct_choice_id from public.exercises where id = p_exercise_id);
end;
$fn$;

comment on function public.staff_exercise_answer is
  'Bonne réponse d''un exercice, réservée à l''équipe éditoriale. Les familles ne lisent jamais cette colonne.';

revoke execute on function public.staff_exercise_answer(uuid) from public, anon, authenticated;
grant execute on function public.staff_exercise_answer(uuid) to authenticated;
