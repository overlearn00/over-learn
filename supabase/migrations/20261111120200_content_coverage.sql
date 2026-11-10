-- ============================================================================
-- LA COUVERTURE DU CONTENU : matière × niveau, et ce qui manque.
--
-- Le tableau de bord de l'équipe comptait les éléments PAR STATUT. C'est utile
-- (« qu'est-ce qui attend une relecture ») mais cela ne répond pas à la seule
-- question qui décide du travail de la semaine : OÙ N'Y A-T-IL RIEN ? Un élève
-- de 5e en anglais qui ouvre l'application et ne trouve aucun exercice publié
-- vit un produit vide, et rien dans l'administration ne le disait.
--
-- La grille est calculée EN BASE, pour trois raisons :
--   * c'est un comptage sur trois tables et deux référentiels — douze niveaux
--     fois trois matières font trente-six cases, et autant d'allers-retours si
--     l'application les comptait une à une ;
--   * iOS et Android auront le même écran d'équipe un jour, avec le même
--     appel ;
--   * en `security invoker`, la RLS s'applique : la fonction ne peut pas
--     montrer plus que ce que l'appelant a le droit de lire. Un parent qui
--     l'appellerait ne compterait que du contenu publié.
--
-- Le compte des RESSOURCES additionne textes et leçons : pour un élève, les
-- deux vivent dans l'onglet « Cours » et se lisent dans le même écran. Les
-- séparer dans la grille ferait deux colonnes qu'on relit toujours ensemble.
-- ============================================================================

create or replace function public.content_coverage()
returns table (
  subject_code text,
  subject_label jsonb,
  level_code text,
  level_label jsonb,
  sort_order integer,
  published_exercises integer,
  published_resources integer,
  draft_exercises integer,
  draft_resources integer
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  with pairs as (
    select s.code as subject_code, s.label as subject_label, s.sort_order as subject_order,
           l.code as level_code, l.label as level_label, l.sort_order as level_order
      from public.subjects as s
     cross join public.school_levels as l
     where s.is_active and l.is_active
  )
  select
    p.subject_code,
    p.subject_label,
    p.level_code,
    p.level_label,
    (p.subject_order * 1000 + p.level_order)::integer,
    (select count(*) from public.exercises as e
      where e.subject_code = p.subject_code and e.level_code = p.level_code
        and e.status = 'published')::integer,
    ((select count(*) from public.texts as t
       where t.subject_code = p.subject_code and t.level_code = p.level_code
         and t.status = 'published')
     + (select count(*) from public.lessons as n
         where n.subject_code = p.subject_code and n.level_code = p.level_code
           and n.status = 'published'))::integer,
    (select count(*) from public.exercises as e
      where e.subject_code = p.subject_code and e.level_code = p.level_code
        and e.status <> 'published')::integer,
    ((select count(*) from public.texts as t
       where t.subject_code = p.subject_code and t.level_code = p.level_code
         and t.status <> 'published')
     + (select count(*) from public.lessons as n
         where n.subject_code = p.subject_code and n.level_code = p.level_code
           and n.status <> 'published'))::integer
    from pairs as p
   order by p.subject_order, p.subject_code, p.level_order;
$fn$;

comment on function public.content_coverage is
  'Grille matière × niveau : publiés et en préparation. security invoker, donc la RLS décide de ce qui est compté.';

revoke execute on function public.content_coverage() from public, anon;
grant execute on function public.content_coverage() to authenticated;
