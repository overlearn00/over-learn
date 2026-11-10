-- LA BONNE RÉPONSE, UNE FOIS LA QUESTION RÉGLÉE — ET PAS UNE SECONDE AVANT.
--
-- Demande de la revue de la phase D, point 3 : le panneau de retour dit « Bien
-- vu ! » ou « Pas tout à fait… » puis explique, mais ne dit jamais QUELLE était
-- la bonne réponse. Un élève qui s'est trompé deux fois repart donc avec une
-- explication et sans la réponse — c'est le moment où il en a le plus besoin.
--
-- POURQUOI UNE FONCTION EN BASE ET NON UNE LECTURE DE COLONNE.
-- `exercises.correct_choice_id` n'est pas lisible par un client depuis
-- `20261107110000_hide_correct_answer.sql` : le privilège SELECT est posé
-- colonne par colonne, et celle-là en est exclue. C'est une bonne décision et
-- elle ne change pas — un enfant avec l'URL de l'API REST lirait la réponse
-- avant de répondre, et toute la mesure s'effondrerait avec.
--
-- Cette fonction ouvre donc une fenêtre ÉTROITE, et la base en tient les
-- barreaux elle-même :
--   1. la série doit appartenir à un enfant du compte appelant ;
--   2. la question doit être RÉGLÉE DANS CETTE SÉRIE : réussie, ou tous les
--      essais consommés. Tant qu'il reste un essai, la fonction ne rend rien,
--      et le second essai continue de mesurer quelque chose ;
--   3. elle rend l'identifiant du choix, pas le texte : l'étiquette est déjà
--      dans le contenu publié que l'écran a sous la main, et la traduire ici
--      serait une deuxième source de vérité.
--
-- Conséquence assumée : un client peut apprendre la bonne réponse d'un exercice
-- qu'il a déjà épuisé. C'est exactement ce que l'écran affiche de toute façon,
-- et il faut avoir consommé ses essais — donc avoir été compté — pour l'obtenir.

create or replace function public.settled_exercise_answer(
  p_session_id uuid,
  p_exercise_id uuid,
  p_item_index integer default 0
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_max_tries integer;
  v_tries integer;
  v_correct boolean;
begin
  select c.parent_id
    into v_parent_id
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  select count(*)::integer, coalesce(bool_or(a.is_correct), false)
    into v_tries, v_correct
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  -- Question encore ouverte : on ne rend RIEN. C'est la même règle que l'écran
  -- applique à l'explication, et c'est elle qui protège le second essai.
  if not v_correct and v_tries < v_max_tries then
    return null;
  end if;

  return (select e.correct_choice_id from public.exercises as e where e.id = p_exercise_id);
end;
$fn$;

comment on function public.settled_exercise_answer is
  'Identifiant du bon choix d''une question RÉGLÉE dans cette série (réussie ou essais épuisés). Rend NULL tant qu''un essai reste : le second essai doit continuer de mesurer quelque chose.';

revoke execute on function public.settled_exercise_answer(uuid, uuid, integer)
  from public, anon, authenticated;
grant execute on function public.settled_exercise_answer(uuid, uuid, integer) to authenticated;
