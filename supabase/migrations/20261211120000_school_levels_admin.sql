-- ============================================================================
-- OUVRIR ET FERMER UN NIVEAU SCOLAIRE (lot N5).
--
-- `school_levels.is_active` existait, la politique d'écriture existait
-- (`school_levels_write_staff`, admin et editor), et personne ne pouvait
-- l'actionner : l'administration n'avait pas d'écran « niveaux ». Ce fichier
-- n'ajoute donc AUCUN droit d'écriture — il pose ce qui manquait pour que
-- l'écran dise la vérité avant qu'on ferme quoi que ce soit :
--
--   1. la couverture d'un niveau FERMÉ, pour pouvoir le rouvrir en sachant ;
--   2. le nombre d'enfants inscrits à ce niveau, avant de le fermer ;
--   3. le droit, pour un parent, de LIRE le niveau de son propre enfant même
--      fermé — sans quoi fermer un niveau renomme l'enfant qui s'y trouve.
--
-- Décision de structure : `docs/adr/0087-ouvrir-et-fermer-un-niveau.md`.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. LA COUVERTURE PEUT ENFIN PARLER DES NIVEAUX FERMÉS.
--
-- `content_coverage()` croisait `subjects` et `school_levels` en ne gardant
-- que les ACTIFS. C'est juste pour le tableau de bord — on y regarde ce qu'on
-- sert — mais cela rendait l'écran des niveaux aveugle là où il doit voir : un
-- niveau fermé n'a pas de case, donc rien ne dit s'il a du contenu, donc
-- personne ne peut décider de le rouvrir.
--
-- Un SECOND comptage à côté aurait dérivé du premier (c'est le genre d'écart
-- qu'on ne découvre qu'en réunion). La fonction prend donc un PARAMÈTRE, avec
-- la valeur par défaut `false` : `content_coverage()` appelée sans argument
-- compte exactement ce qu'elle comptait, le tableau de bord ne change pas, et
-- un seul corps SQL compte pour tout le produit.
--
-- `drop` puis `create` et non `create or replace` : on ne peut pas ajouter un
-- argument à une fonction existante sans la remplacer, et deux surcharges
-- (avec et sans argument) rendraient `content_coverage()` ambiguë — PostgREST
-- l'appelle précisément sans argument. Les privilèges sont donc reposés
-- ci-dessous : une fonction neuve est exécutable par PUBLIC par défaut, ce que
-- `supabase/tests/50_privileges.sql` refuse.
-- ---------------------------------------------------------------------------

drop function if exists public.content_coverage();

create function public.content_coverage(p_include_closed boolean default false)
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
     where s.is_active and (p_include_closed or l.is_active)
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
  'Grille matière × niveau : publiés et en préparation. security invoker, donc la RLS décide de ce qui est compté. p_include_closed = true ajoute les niveaux fermés, pour l''écran qui les ouvre et les ferme — la RLS ne les montre de toute façon qu''à admin et editor.';

revoke execute on function public.content_coverage(boolean) from public, anon;
grant execute on function public.content_coverage(boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. COMBIEN D'ENFANTS CE NIVEAU PORTE-T-IL.
--
-- Avant de fermer la Seconde, l'écran doit dire combien d'enfants y sont
-- inscrits. Ce compte vit EN BASE et non dans Next.js, pour la raison
-- habituelle : iOS et Android auront le même écran d'équipe, et une règle
-- écrite côté web ne serait appliquée que sur un client sur trois.
--
-- `SECURITY DEFINER`, et c'est le choix qui demande une justification.
-- `children_select_staff` n'ouvre la lecture des profils qu'à `admin` et
-- `support` : un `editor` — qui a pourtant le droit d'ouvrir et de fermer un
-- niveau — n'en lit aucun. En `security invoker`, la fonction lui aurait donc
-- rendu ZÉRO partout. Un refus affiché en zéro est le défaut qu'on a déjà payé
-- une fois sur la grille de couverture (revue de la phase D) : ici, il ferait
-- fermer un niveau en croyant qu'il ne porte personne.
--
-- Ce que la fonction rend reste un NOMBRE PAR NIVEAU. Aucun prénom, aucun
-- identifiant, aucune façon de remonter à un enfant : un écran d'équipe n'a
-- pas à nommer les enfants pour dire combien ils sont. Et elle refuse
-- explicitement (42501) qui n'est pas de l'équipe, au lieu de rendre une
-- grille vide : l'écran peut alors dire « je ne sais pas » plutôt que « zéro ».
-- ---------------------------------------------------------------------------

create function public.children_count_by_level()
returns table (level_code text, children integer)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not public.is_staff(array['admin', 'editor', 'support']::public.staff_role[]) then
    raise exception 'Le compte des enfants par niveau est réservé à l''équipe.'
      using errcode = 'insufficient_privilege';
  end if;

  return query
    select l.code,
           (select count(*) from public.children as c where c.level_code = l.code)::integer
      from public.school_levels as l
     order by l.sort_order;
end;
$fn$;

comment on function public.children_count_by_level is
  'Nombre d''enfants inscrits par niveau, tous niveaux compris (fermés aussi). Un nombre, jamais un prénom. security definer parce qu''un editor a le droit de fermer un niveau sans avoir celui de lire les profils (children_select_staff ne cite que admin et support) : en invoker, il aurait lu zéro partout. Refuse 42501 hors équipe.';

revoke execute on function public.children_count_by_level() from public, anon;
grant execute on function public.children_count_by_level() to authenticated;

-- ---------------------------------------------------------------------------
-- 3. UN PARENT LIT LE NIVEAU DE SON PROPRE ENFANT, MÊME FERMÉ.
--
-- `school_levels_read_active` ne montre que les niveaux actifs, et c'est la
-- bonne règle : une liste fermée côté client devient alors impossible à
-- oublier. Mais elle a une conséquence que personne n'avait vue avant de
-- pouvoir fermer un niveau pour de vrai.
--
-- `child_for_device` et `children_for_device` joignent `school_levels` pour
-- rendre `level_label`, en `security invoker`. Fermer la Seconde pendant qu'un
-- enfant y est inscrit rend donc ce label NULL pour son parent : la fiche, le
-- tableau de bord familial, l'accueil de l'enfant et les trois clients
-- retombent sur le code brut (« 2nde »). L'enfant n'a pas changé de niveau, et
-- pourtant son niveau a changé de nom à l'écran.
--
-- La politique ci-dessous est additive et bornée au strict nécessaire : le
-- niveau d'un enfant DE CE COMPTE. Elle ne révèle rien qu'un parent ne sache
-- déjà — c'est lui qui a inscrit son enfant à ce niveau — et le sous-select
-- sur `children` reste soumis à la RLS de `children`.
--
-- Elle vit en base plutôt que dans l'écran parce que les trois clients lisent
-- la même fonction : un repli écrit côté web aurait laissé iOS et Android
-- afficher le code.
-- ---------------------------------------------------------------------------

create policy school_levels_read_own_child on public.school_levels
  for select to authenticated
  using (
    exists (
      select 1 from public.children as c
       where c.parent_id = auth.uid()
         and c.level_code = school_levels.code
    )
  );

-- ---------------------------------------------------------------------------
-- 4. LES TEXTES DE L'ÉCRAN.
--
-- Valeurs initiales : Aïda les reformule depuis /admin/textes-interface, sans
-- déploiement. `on conflict (key, lang) do nothing` est la convention de la
-- maison : aucun texte déjà saisi n'est réécrit.
-- ---------------------------------------------------------------------------

insert into public.ui_strings (key, lang, value, context) values

  -- La porte dans la barre latérale, groupe « Référentiels ».
  ('admin.nav.levels', 'fr', 'Niveaux', 'Administration, barre latérale'),
  ('admin.nav.levels', 'en', 'Levels', 'Admin sidebar'),

  ('admin.levels.title', 'fr', 'Niveaux scolaires', 'Titre de l''écran'),
  ('admin.levels.title', 'en', 'School levels', 'Screen title'),

  ('admin.levels.intro', 'fr',
   'Les douze niveaux, du CP à la Terminale. Un niveau décoché n''est plus proposé aux familles qui créent un profil, et n''apparaît plus sur le site : c''est ainsi qu''on n''annonce que ce qu''on sert. Fermer un niveau ne retire rien à l''enfant qui y est déjà inscrit, et ne supprime aucun contenu.',
   'Chapeau de l''écran des niveaux'),
  ('admin.levels.intro', 'en',
   'All twelve levels, from Year 2 to Year 13. An unchecked level is no longer offered to families creating a profile, and no longer appears on the site: that is how we only advertise what we actually serve. Closing a level takes nothing away from a child already enrolled in it, and deletes no content.',
   'School levels screen intro'),

  ('admin.level.cycle', 'fr', 'Cycle', 'En-tête de colonne'),
  ('admin.level.cycle', 'en', 'Cycle', 'Column header'),

  ('admin.cycle.primaire', 'fr', 'Primaire', 'Cycle scolaire'),
  ('admin.cycle.primaire', 'en', 'Primary', 'School cycle'),

  ('admin.cycle.college', 'fr', 'Collège', 'Cycle scolaire'),
  ('admin.cycle.college', 'en', 'Middle school', 'School cycle'),

  ('admin.cycle.lycee', 'fr', 'Lycée', 'Cycle scolaire'),
  ('admin.cycle.lycee', 'en', 'High school', 'School cycle'),

  ('admin.level.coverage', 'fr', 'Contenu publié', 'En-tête de colonne'),
  ('admin.level.coverage', 'en', 'Published content', 'Column header'),

  ('admin.level.children', 'fr', 'Enfants inscrits', 'En-tête de colonne'),
  ('admin.level.children', 'en', 'Enrolled children', 'Column header'),

  ('admin.level.children.count', 'fr',
   '{count, plural, =0 {Aucun enfant} one {# enfant} other {# enfants}}',
   'Nombre d''enfants inscrits à un niveau'),
  ('admin.level.children.count', 'en',
   '{count, plural, =0 {No children} one {# child} other {# children}}',
   'Number of children enrolled in a level'),

  ('admin.level.active', 'fr', 'Proposé aux familles', 'Case à cocher'),
  ('admin.level.active', 'en', 'Offered to families', 'Checkbox'),

  ('admin.level.active.hint', 'fr',
   'Décoché, ce niveau disparaît du choix de niveau à la création d''un profil. Les enfants qui y sont déjà gardent le leur, et le contenu publié reste publié.',
   'Explication de la case « proposé aux familles »'),
  ('admin.level.active.hint', 'en',
   'Unchecked, this level disappears from the level picker when a profile is created. Children already enrolled keep theirs, and published content stays published.',
   'Hint for the "offered to families" checkbox'),

  ('admin.level.open', 'fr', 'Proposé', 'Pastille d''état d''un niveau'),
  ('admin.level.open', 'en', 'Offered', 'Level status pill'),

  ('admin.level.closed.warning', 'fr',
   'Ce niveau a du contenu publié : fermé, personne ne le lira plus.',
   'Averti sur l''écran des niveaux, pour un niveau fermé qui a du contenu'),
  ('admin.level.closed.warning', 'en',
   'This level has published content: closed, nobody will read it any more.',
   'Warning on the levels screen, for a closed level that has content'),

  -- Le libellé d'un niveau fermé dans les listes de l'administration : Aïda
  -- doit pouvoir écrire pour un niveau qu'on prépare, donc le voir dans ses
  -- filtres, marqué pour ce qu'il est.
  ('admin.level.closedOption', 'fr', '{label} (fermé)',
   'Un niveau fermé dans une liste de l''administration'),
  ('admin.level.closedOption', 'en', '{label} (closed)',
   'A closed level in an admin list'),

  -- Côté famille : la fiche d'un enfant inscrit à un niveau fermé.
  ('children.level.closed.hint', 'fr',
   'Ce niveau n''est plus proposé aux nouveaux profils. Il reste celui de votre enfant tant que vous ne le changez pas.',
   'Fiche d''un enfant dont le niveau a été fermé'),
  ('children.level.closed.hint', 'en',
   'This level is no longer offered for new profiles. It stays your child''s level unless you change it.',
   'Child record whose level has been closed')

on conflict (key, lang) do nothing;

-- ---------------------------------------------------------------------------
-- COMMIT TEMPORAIRE — À RETIRER DANS LA MÊME PULL REQUEST.
--
-- Le brief N5 exige qu'on ait VU le test pgTAP échouer : un test de sécurité
-- qu'on n'a jamais vu rouge ne prouve rien. La machine n'a pas la place pour
-- une base locale (`supabase start` est interdit par les règles du projet), on
-- élargit donc la politique d'écriture à `tutor` ici, le temps d'une exécution
-- de la CI, et on revient en arrière au commit suivant.
-- ---------------------------------------------------------------------------

alter policy school_levels_write_staff on public.school_levels
  using (public.is_staff(array['admin', 'editor', 'tutor']::public.staff_role[]))
  with check (public.is_staff(array['admin', 'editor', 'tutor']::public.staff_role[]));
