-- NOUVEAU MODÈLE D'EXERCICE.
--
-- Avant : trois colonnes figées (prompt, choices, explanation), chacune en
-- JSONB par langue. Le format des choix n'était contrôlé que par un
-- jsonb_typeof et un compte minimal : rien n'empêchait un libellé manquant
-- dans une langue, ou une clé inventée.
--
-- Après : une seule colonne `content`, dont la FORME est validée par un schéma
-- JSON versionné. Ce que cela achète :
--   - un libellé de choix traduit, avec le français obligatoire ;
--   - un format que les trois clients peuvent typer à l'identique ;
--   - une évolution explicite (schema_version), au lieu d'une dérive silencieuse.

-- Cohérence des identifiants de choix entre les langues, et existence de la
-- bonne réponse. Le schéma JSON ne peut pas l'exprimer : il valide chaque
-- langue isolément, pas la relation entre elles.
create or replace function public.exercise_choices_consistent(
  p_content jsonb,
  p_correct_choice_id text
)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  with per_lang as (
    select lang.key as lang,
           (select array_agg(choice ->> 'id' order by choice ->> 'id')
              from jsonb_array_elements(lang.value -> 'choices') as choice) as ids
      from jsonb_each(p_content) as lang
  )
  select
    -- toutes les langues décrivent les mêmes choix
    (select count(distinct ids) from per_lang) = 1
    -- et la bonne réponse fait partie de ces choix (containment de tableau :
    -- `= any (sous-requête)` comparerait un texte à un tableau)
    and coalesce((select ids from per_lang limit 1), array[]::text[])
          @> array[p_correct_choice_id]
$fn$;

comment on function public.exercise_choices_consistent is
  'Vérifie que toutes les langues d''un contenu décrivent les mêmes choix et que la bonne réponse existe.';

revoke execute on function public.exercise_choices_consistent(jsonb, text) from public, anon, authenticated;
grant execute on function public.exercise_choices_consistent(jsonb, text) to authenticated;

-- ---------------------------------------------------------------- exercises
alter table public.exercises
  add column content jsonb,
  add column schema_version integer not null default 1,
  -- Marque le contenu de démonstration, pour pouvoir le retirer d'un bloc
  -- avant d'ouvrir le service à de vraies familles.
  add column is_demo boolean not null default false,
  -- Publication programmée. NULL = visible dès que le statut est `published`.
  add column publish_at timestamptz;

-- Reprise des données déjà en base (sans effet sur une base neuve, où le seed
-- passe après les migrations).
update public.exercises as e
   set content = (
     select jsonb_object_agg(
              lang.key,
              jsonb_build_object(
                'prompt', lang.value,
                'explanation', coalesce(e.explanation ->> lang.key, e.explanation ->> 'fr'),
                'choices', (
                  select jsonb_agg(jsonb_build_object(
                           'id', choice ->> 'id',
                           'label', coalesce(choice -> 'label' ->> lang.key,
                                             choice -> 'label' ->> 'fr',
                                             choice ->> 'id')))
                    from jsonb_array_elements(e.choices) as choice
                )
              )
            )
       from jsonb_each_text(e.prompt) as lang
   )
 where e.prompt is not null;

alter table public.exercises
  alter column content set not null,
  drop column prompt,
  drop column choices,
  drop column explanation;

alter table public.exercises
  add constraint exercises_content_matches_schema
    check (extensions.jsonb_matches_schema(
             public.content_schema('exercise', schema_version)::json,
             content)),
  add constraint exercises_choices_consistent
    check (public.exercise_choices_consistent(content, correct_choice_id)),
  add constraint exercises_schema_version_known
    check (public.content_schema('exercise', schema_version) is not null);

-- Les mêmes drapeaux sur les autres contenus : la suppression du jeu de
-- démonstration doit pouvoir tout emporter d'un coup.
alter table public.texts
  add column is_demo boolean not null default false,
  add column publish_at timestamptz;

alter table public.badges
  add column is_demo boolean not null default false;
