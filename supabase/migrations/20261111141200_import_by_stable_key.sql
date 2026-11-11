-- EXPORTER, CORRIGER DANS UN TABLEUR, RÉIMPORTER.
--
-- C'est ce que l'écran d'import promet depuis la phase 3d — « le fichier
-- produit a EXACTEMENT les colonnes du modèle d'import : on peut donc
-- exporter, corriger dans un tableur, et réimporter ». La recette manuelle du
-- 11 novembre 2026 a éprouvé l'aller-retour sur les trois types, et il ne
-- marchait pour aucun (n° 6 à 8). L'import ne savait que CRÉER :
--
--   * un texte réimporté se heurtait à son propre identifiant d'adresse,
--     « déjà pris par un texte existant » ;
--   * une leçon aussi ;
--   * un exercice n'avait AUCUNE clé, donc il se dédoublait en silence —
--     le pire des trois, parce que rien ne le signalait.
--
-- CE QUE CETTE MIGRATION APPORTE.
--
-- 1. UNE CLÉ STABLE POUR LES EXERCICES (`exercises.code`). Un texte et une
--    leçon avaient déjà la leur, l'identifiant d'adresse ; un exercice n'a pas
--    d'adresse publique, donc il n'avait rien. Le code est une clé ÉDITORIALE,
--    comme celle des formules tarifaires : courte, stable, portable dans un
--    tableur. Ce n'est pas un identifiant interne — on continue de ne jamais
--    exporter d'`uuid`, qui ne sert qu'à se tromper.
--
-- 2. UN CHOIX EXPLICITE, « mettre à jour l'existant ». Par défaut, l'import
--    CRÉE et refuse ce qui existe déjà : c'est la protection d'Aïda contre le
--    fichier de la semaine dernière réimporté par mégarde. Quand elle coche la
--    case, les lignes dont la clé existe sont mises à jour.
--
--    LE STATUT N'EST JAMAIS TOUCHÉ par une mise à jour : corriger une faute de
--    frappe dans un exercice publié ne doit ni le dépublier, ni republier un
--    brouillon. La publication reste un geste à part, derrière sa garde.
--
-- 3. UNE LEÇON S'IMPORTE TOUT ENTIÈRE OU PAS DU TOUT. Une leçon occupe
--    plusieurs lignes, une par section. Si la troisième était refusée, la
--    leçon entrait quand même — amputée, et personne ne le voyait. Les lignes
--    d'une leçon dont une seule ligne est mauvaise sont désormais toutes
--    écartées, et le rapport le dit sur chacune.

-- ============================================================ 1. la clé
alter table public.exercises add column if not exists code text;

comment on column public.exercises.code is
  'Clé éditoriale stable, portable dans un tableur. Sert d''ancre à l''aller-retour export/import. Ce n''est pas un identifiant interne : elle se lit, se tape et se garde.';

-- Les exercices déjà en base en reçoivent une, dérivée de leur identifiant :
-- sans cela, le premier export les rendrait sans clé et le réimport les
-- dédoublerait — exactement le défaut qu'on corrige.
update public.exercises
   set code = 'ex-' || left(replace(id::text, '-', ''), 10)
 where code is null;

alter table public.exercises
  alter column code set default ('ex-' || left(replace(extensions.gen_random_uuid()::text, '-', ''), 10));

alter table public.exercises alter column code set not null;

alter table public.exercises
  add constraint exercises_code_format check (code ~ '^[a-z0-9]+(-[a-z0-9]+)*$');

create unique index if not exists exercises_code_key on public.exercises (code);

-- LE PRIVILÈGE DE LECTURE SE DONNE COLONNE PAR COLONNE sur cette table depuis
-- `20261107110000_hide_correct_answer.sql` : `correct_choice_id` ne doit pas
-- être lisible par un client. Une colonne NEUVE n'est donc lisible par
-- personne tant qu'on ne l'a pas dite — et l'export, l'administration et la
-- liste des exercices en auraient toutes hérité d'un « permission denied »
-- qui ne nomme pas la colonne fautive.
--
-- `code` n'est pas un secret : c'est une clé éditoriale, faite pour être lue,
-- tapée et recopiée dans un tableur. La RLS continue de décider QUELLES
-- LIGNES chacun voit.
grant select (code) on public.exercises to anon, authenticated;

-- ====================================== 2. le code entre dans le format
-- Les colonnes viennent de la base, et le modèle à télécharger comme la
-- validation en découlent : les trois ne peuvent donc pas diverger.
create or replace function public.content_import_columns(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $fn$
  select case p_kind
    when 'text' then array[
      'slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'
    ]
    when 'exercise' then array[
      'code', 'type', 'subject_code', 'level_code', 'text_slug',
      'prompt_fr', 'choice_1', 'choice_2', 'choice_3', 'choice_4',
      'correct', 'explanation_fr'
    ]
    when 'lesson' then array[
      'slug', 'subject_code', 'level_code', 'title_fr', 'summary_fr',
      'section_heading_fr', 'section_body_fr', 'section_kind'
    ]
    else null
  end
$fn$;

comment on function public.content_import_columns is
  'Colonnes attendues dans le tableau d''import. Sert aussi à construire le modèle à télécharger et le fichier d''export : les trois ne peuvent pas diverger.';

revoke execute on function public.content_import_columns(text) from public, anon;
grant execute on function public.content_import_columns(text) to authenticated;

-- ============================ 3. la validation connaît le choix de l'import
-- Le paramètre change la signature : CREATE OR REPLACE créerait une surcharge,
-- et deux fonctions de même nom finiraient par diverger. D'où le DROP.
drop function if exists public.content_import_row_errors(text, jsonb, text[]);

create function public.content_import_row_errors(
  p_kind text,
  p_row jsonb,
  p_seen_keys text[],
  p_update_existing boolean default false
)
returns text[]
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_errors text[] := array[]::text[];
  v_slug text;
  v_code text;
  v_subject text;
  v_level text;
  v_theme text;
  v_type text;
  v_text_slug text;
  v_kind_label text;
  v_correct integer;
  v_filled integer := 0;
  v_labels text[];
  -- `v_i` n'est PAS déclarée : la boucle `for … in 1..4` déclare la sienne, et
  -- une variable de même nom déclarée ici resterait inutilisée tout en
  -- masquant celle de la boucle (`plpgsql_check` le signale).
begin
  v_subject := btrim(coalesce(p_row ->> 'subject_code', ''));
  v_level := btrim(coalesce(p_row ->> 'level_code', ''));

  if not exists (select 1 from public.subjects as s
                  where s.code = v_subject and s.is_active) then
    v_errors := v_errors || format('la matière « %s » n''existe pas ou n''est pas active', v_subject);
  end if;

  if not exists (select 1 from public.school_levels as l
                  where l.code = v_level and l.is_active) then
    v_errors := v_errors || format('le niveau « %s » n''existe pas ou n''est pas actif', v_level);
  end if;

  -- ------------------------------------------------------------------ texte
  if p_kind = 'text' then
    v_slug := btrim(coalesce(p_row ->> 'slug', ''));
    v_theme := btrim(coalesce(p_row ->> 'theme_slug', ''));

    if v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
      v_errors := v_errors ||
        'l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent'::text;
    elsif v_slug = any (p_seen_keys) then
      -- Deux fois le même identifiant DANS LE FICHIER : la deuxième ligne
      -- écraserait la première sans que personne ne l'ait demandé.
      v_errors := v_errors || format('l''identifiant « %s » apparaît deux fois dans le fichier', v_slug);
    elsif not p_update_existing
          and exists (select 1 from public.texts as t where t.slug = v_slug) then
      v_errors := v_errors ||
        format('l''identifiant « %s » est déjà pris : cochez « mettre à jour l''existant » pour le remplacer', v_slug);
    end if;

    if not exists (select 1 from public.themes as th where th.slug = v_theme) then
      v_errors := v_errors || format('le thème « %s » n''existe pas', v_theme);
    end if;

    if length(btrim(coalesce(p_row ->> 'title_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'body_fr', ''))) = 0 then
      v_errors := v_errors || 'le texte français est vide'::text;
    end if;

    return v_errors;
  end if;

  -- ---------------------------------------------------------------- leçon
  if p_kind = 'lesson' then
    v_slug := btrim(coalesce(p_row ->> 'slug', ''));

    if v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
      v_errors := v_errors ||
        'l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent'::text;
    elsif v_slug = any (p_seen_keys) then
      -- Attendu pour une leçon : ce sont les sections successives de la même
      -- leçon, et le contrôle d'unicité doit les laisser passer.
      null;
    elsif not p_update_existing
          and exists (select 1 from public.lessons as l where l.slug = v_slug) then
      v_errors := v_errors ||
        format('l''identifiant « %s » est déjà pris : cochez « mettre à jour l''existant » pour le remplacer', v_slug);
    end if;

    if length(btrim(coalesce(p_row ->> 'title_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'summary_fr', ''))) = 0 then
      v_errors := v_errors || 'le résumé français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'section_heading_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre de section français est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'section_body_fr', ''))) = 0 then
      v_errors := v_errors || 'le contenu de section français est vide'::text;
    end if;

    v_kind_label := btrim(coalesce(p_row ->> 'section_kind', ''));
    if v_kind_label <> '' and v_kind_label not in ('notion', 'exemple', 'astuce') then
      v_errors := v_errors ||
        format('la nature de section « %s » est inconnue : notion, exemple ou astuce (ou vide)', v_kind_label);
    end if;

    return v_errors;
  end if;

  -- -------------------------------------------------------------- exercice
  if p_kind = 'exercise' then
    v_code := btrim(coalesce(p_row ->> 'code', ''));
    v_type := btrim(coalesce(p_row ->> 'type', ''));
    v_text_slug := btrim(coalesce(p_row ->> 'text_slug', ''));

    -- Le code est FACULTATIF : une ligne sans code est une création, et c'est
    -- ce que fait une autrice qui part du modèle vide. Rempli, il doit être
    -- une clé valable.
    if v_code <> '' then
      if v_code !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
        v_errors := v_errors ||
          'le code doit être en minuscules, chiffres et tirets, sans espace ni accent'::text;
      elsif v_code = any (p_seen_keys) then
        v_errors := v_errors || format('le code « %s » apparaît deux fois dans le fichier', v_code);
      elsif not p_update_existing
            and exists (select 1 from public.exercises as e where e.code = v_code) then
        v_errors := v_errors ||
          format('le code « %s » est déjà pris : cochez « mettre à jour l''existant » pour le remplacer', v_code);
      end if;
    end if;

    if v_type not in ('reformulation', 'comprehension', 'positioning') then
      v_errors := v_errors ||
        format('le type « %s » est inconnu : reformulation, comprehension ou positioning', v_type);
    end if;

    if length(btrim(coalesce(p_row ->> 'prompt_fr', ''))) = 0 then
      v_errors := v_errors || 'la consigne française est vide'::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'explanation_fr', ''))) = 0 then
      v_errors := v_errors || 'l''explication française est vide'::text;
    end if;

    v_labels := array[
      btrim(coalesce(p_row ->> 'choice_1', '')),
      btrim(coalesce(p_row ->> 'choice_2', '')),
      btrim(coalesce(p_row ->> 'choice_3', '')),
      btrim(coalesce(p_row ->> 'choice_4', ''))
    ];

    for v_i in 1..4 loop
      if length(v_labels[v_i]) > 0 then
        v_filled := v_filled + 1;
      end if;
    end loop;

    if v_filled < 2 then
      v_errors := v_errors || 'il faut au moins deux propositions'::text;
    end if;

    begin
      v_correct := (btrim(coalesce(p_row ->> 'correct', '')))::integer;
    exception when others then
      v_correct := null;
    end;

    if v_correct is null or v_correct < 1 or v_correct > 4 then
      v_errors := v_errors || 'la colonne « correct » doit valoir 1, 2, 3 ou 4'::text;
    elsif length(v_labels[v_correct]) = 0 then
      v_errors := v_errors ||
        format('la colonne « correct » désigne la proposition %s, qui est vide', v_correct);
    end if;

    if v_type = 'comprehension' then
      if v_text_slug = '' then
        v_errors := v_errors ||
          'un exercice de compréhension doit indiquer le texte auquel il se rattache'::text;
      elsif not exists (select 1 from public.texts as t where t.slug = v_text_slug) then
        v_errors := v_errors || format('le texte « %s » n''existe pas', v_text_slug);
      end if;
    elsif v_text_slug <> '' and not exists (
      select 1 from public.texts as t where t.slug = v_text_slug
    ) then
      v_errors := v_errors || format('le texte « %s » n''existe pas', v_text_slug);
    end if;

    return v_errors;
  end if;

  return array['type d''import inconnu'::text];
end;
$fn$;

revoke execute on function public.content_import_row_errors(text, jsonb, text[], boolean)
  from public, anon, authenticated;

-- ====================== 4. la clé d'une ligne, une seule définition
create or replace function public.content_import_key(p_kind text, p_row jsonb)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select case p_kind
    when 'exercise' then nullif(btrim(coalesce(p_row ->> 'code', '')), '')
    else nullif(btrim(coalesce(p_row ->> 'slug', '')), '')
  end
$fn$;

comment on function public.content_import_key is
  'La clé stable d''une ligne d''import : le code pour un exercice, l''identifiant d''adresse ailleurs. NULL quand la ligne n''en porte pas — c''est alors une création.';

revoke execute on function public.content_import_key(text, jsonb) from public, anon, authenticated;

-- ========================================= 5. l'aperçu avant l'import
drop function if exists public.validate_content_import(text, jsonb);

create function public.validate_content_import(
  p_kind text,
  p_rows jsonb,
  p_update_existing boolean default false
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_report jsonb := '[]'::jsonb;
  v_line integer := 0;
  v_valid integer := 0;
  v_seen text[] := array[]::text[];
  v_key text;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if public.content_import_columns(p_kind) is null then
    raise exception 'Type d''import inconnu : %.', p_kind using errcode = 'OL035';
  end if;

  if jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Le tableau de lignes est attendu.' using errcode = 'OL050';
  end if;

  -- Le plafond s'applique DÈS LA VALIDATION : un rapport de dix mille lignes
  -- coûte déjà la mémoire qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
  end if;

  for v_row in select value from jsonb_array_elements(p_rows) loop
    -- La ligne 1 du fichier est l'en-tête : la première ligne de données est
    -- la 2. Le rapport doit désigner la ligne que la personne voit dans son
    -- tableur, pas un index de tableau.
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen, p_update_existing);

    v_key := public.content_import_key(p_kind, v_row);
    if v_key is not null then
      v_seen := v_seen || v_key;
    end if;

    if array_length(v_errors, 1) is null then
      v_valid := v_valid + 1;
    end if;

    v_report := v_report || jsonb_build_object(
      'line', v_line + 1,
      'ok', array_length(v_errors, 1) is null,
      'errors', to_jsonb(v_errors)
    );
  end loop;

  return jsonb_build_object(
    'kind', p_kind,
    'total', v_line,
    'valid', v_valid,
    'rejected', v_line - v_valid,
    'rows', v_report
  );
end;
$fn$;

comment on function public.validate_content_import is
  'Contrôle un tableau d''import sans rien écrire, ligne par ligne. Le choix « mettre à jour l''existant » change ce qui est refusé : sans lui, une clé déjà prise est une erreur.';

revoke execute on function public.validate_content_import(text, jsonb, boolean) from public, anon;
grant execute on function public.validate_content_import(text, jsonb, boolean) to authenticated;

-- ============================================== 6. l'import lui-même
drop function if exists public.import_content(text, jsonb);

create function public.import_content(
  p_kind text,
  p_rows jsonb,
  p_update_existing boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_line integer := 0;
  v_created integer := 0;
  v_updated integer := 0;
  v_rejected jsonb := '[]'::jsonb;
  v_seen text[] := array[]::text[];
  v_bad_lessons text[] := array[]::text[];
  v_bad_lines integer[] := array[]::integer[];
  v_labels text[];
  v_choices jsonb;
  v_correct integer;
  -- `v_i` n'est pas déclarée : voir la note dans content_import_row_errors.
  v_ids text[] := array['a', 'b', 'c', 'd'];
  v_rank integer;
  v_text_id uuid;
  v_key text;
  v_code text;
  v_section jsonb;
  v_existing uuid;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if public.content_import_columns(p_kind) is null then
    raise exception 'Type d''import inconnu : %.', p_kind using errcode = 'OL035';
  end if;

  if jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Le tableau de lignes est attendu.' using errcode = 'OL050';
  end if;

  -- PLAFOND DE LIGNES (phase 4). L'import tient dans UNE transaction, et un
  -- fichier de dix mille lignes n'est pas un import mais un incident. Le refus
  -- vient AVANT toute lecture de ligne, sinon on aurait déjà dépensé la mémoire
  -- qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
  end if;

  -- ------------------------------------------------- PREMIÈRE PASSE : lire
  -- On valide TOUT avant d'écrire QUOI QUE CE SOIT. C'est ce qui permet à une
  -- leçon d'entrer tout entière ou pas du tout : on ne peut pas savoir, à la
  -- ligne 1, qu'une ligne 3 sera mauvaise.
  for v_row in select value from jsonb_array_elements(p_rows) loop
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen, p_update_existing);
    v_key := public.content_import_key(p_kind, v_row);

    if array_length(v_errors, 1) is not null then
      v_bad_lines := v_bad_lines || v_line;
      v_rejected := v_rejected || jsonb_build_object(
        'line', v_line + 1,
        'errors', to_jsonb(v_errors)
      );
      -- Une leçon dont UNE ligne est mauvaise est perdue en entier.
      if p_kind = 'lesson' and v_key is not null then
        v_bad_lessons := v_bad_lessons || v_key;
      end if;
    end if;

    if v_key is not null then
      v_seen := v_seen || v_key;
    end if;
  end loop;

  -- Les lignes SAINES d'une leçon condamnée sont écartées elles aussi, et le
  -- rapport le dit : sans cela, la personne verrait « 2 importées » sur une
  -- leçon de trois sections et croirait l'affaire close.
  if array_length(v_bad_lessons, 1) is not null then
    v_line := 0;
    for v_row in select value from jsonb_array_elements(p_rows) loop
      v_line := v_line + 1;
      v_key := public.content_import_key(p_kind, v_row);

      if v_key = any (v_bad_lessons) and not (v_line = any (v_bad_lines)) then
        v_bad_lines := v_bad_lines || v_line;
        v_rejected := v_rejected || jsonb_build_object(
          'line', v_line + 1,
          'errors', to_jsonb(array[
            format('une autre ligne de la leçon « %s » a été refusée : la leçon entière est écartée', v_key)
          ])
        );
      end if;
    end loop;
  end if;

  -- ----------------------------------------------- SECONDE PASSE : écrire
  v_line := 0;
  v_seen := array[]::text[];

  for v_row in select value from jsonb_array_elements(p_rows) loop
    v_line := v_line + 1;
    if v_line = any (v_bad_lines) then
      continue;
    end if;

    v_key := public.content_import_key(p_kind, v_row);

    -- ------------------------------------------------------------- texte
    if p_kind = 'text' then
      select id into v_existing from public.texts where slug = v_key;

      if v_existing is not null then
        -- LE STATUT N'EST PAS TOUCHÉ : corriger une faute de frappe dans un
        -- texte publié ne doit pas le dépublier.
        update public.texts set
          subject_code = btrim(v_row ->> 'subject_code'),
          level_code   = btrim(v_row ->> 'level_code'),
          theme_slug   = btrim(v_row ->> 'theme_slug'),
          title        = jsonb_set(coalesce(title, '{}'::jsonb), '{fr}',
                                   to_jsonb(btrim(v_row ->> 'title_fr'))),
          body         = jsonb_set(coalesce(body, '{}'::jsonb), '{fr}',
                                   to_jsonb(btrim(v_row ->> 'body_fr')))
         where id = v_existing;
        v_updated := v_updated + 1;
      else
        insert into public.texts (
          slug, subject_code, level_code, theme_slug, title, body, status, created_by
        ) values (
          v_key,
          btrim(v_row ->> 'subject_code'),
          btrim(v_row ->> 'level_code'),
          btrim(v_row ->> 'theme_slug'),
          jsonb_build_object('fr', btrim(v_row ->> 'title_fr')),
          jsonb_build_object('fr', btrim(v_row ->> 'body_fr')),
          'draft',
          auth.uid()
        );
        v_created := v_created + 1;
      end if;

    -- ------------------------------------------------------------- leçon
    elsif p_kind = 'lesson' then
      v_section := jsonb_strip_nulls(jsonb_build_object(
        'heading', btrim(v_row ->> 'section_heading_fr'),
        'body', btrim(v_row ->> 'section_body_fr'),
        'kind', nullif(btrim(coalesce(v_row ->> 'section_kind', '')), '')
      ));

      if v_key = any (v_seen) then
        -- Lignes suivantes de la MÊME leçon : la section s'ajoute à la fin.
        -- `jsonb_insert` avec l'index -1 et `insert_after` à vrai ajoute après
        -- le dernier élément ; `jsonb_set` aurait REMPLACÉ ce dernier élément.
        update public.lessons as l
           set content = jsonb_insert(
                 l.content, array['fr', 'sections', '-1'], v_section, true
               )
         where l.slug = v_key;
      else
        select id into v_existing from public.lessons where slug = v_key;

        if v_existing is not null then
          -- Le fichier porte TOUTES les sections de la leçon : la première
          -- ligne remplace donc le contenu entier, les suivantes s'ajoutent.
          -- Garder les anciennes sections les mélangerait aux nouvelles.
          update public.lessons set
            subject_code = btrim(v_row ->> 'subject_code'),
            level_code   = btrim(v_row ->> 'level_code'),
            title        = jsonb_set(coalesce(title, '{}'::jsonb), '{fr}',
                                     to_jsonb(btrim(v_row ->> 'title_fr'))),
            content      = jsonb_set(coalesce(content, '{}'::jsonb), '{fr}',
                             jsonb_build_object(
                               'summary', btrim(v_row ->> 'summary_fr'),
                               'sections', jsonb_build_array(v_section)
                             ))
           where id = v_existing;
          v_updated := v_updated + 1;
        else
          insert into public.lessons (
            slug, subject_code, level_code, title, content, status, created_by
          ) values (
            v_key,
            btrim(v_row ->> 'subject_code'),
            btrim(v_row ->> 'level_code'),
            jsonb_build_object('fr', btrim(v_row ->> 'title_fr')),
            jsonb_build_object('fr', jsonb_build_object(
              'summary', btrim(v_row ->> 'summary_fr'),
              'sections', jsonb_build_array(v_section)
            )),
            'draft',
            auth.uid()
          );
          v_created := v_created + 1;
        end if;

        v_seen := v_seen || v_key;
      end if;

    -- ---------------------------------------------------------- exercice
    else
      v_labels := array[
        btrim(coalesce(v_row ->> 'choice_1', '')),
        btrim(coalesce(v_row ->> 'choice_2', '')),
        btrim(coalesce(v_row ->> 'choice_3', '')),
        btrim(coalesce(v_row ->> 'choice_4', ''))
      ];

      v_correct := (btrim(v_row ->> 'correct'))::integer;
      v_choices := '[]'::jsonb;
      v_rank := 0;

      for v_i in 1..4 loop
        if length(v_labels[v_i]) > 0 then
          v_rank := v_rank + 1;
          v_choices := v_choices || jsonb_build_object('id', v_ids[v_rank], 'label', v_labels[v_i]);
          if v_i = v_correct then
            v_correct := v_rank;
          end if;
        end if;
      end loop;

      v_text_id := null;
      if btrim(coalesce(v_row ->> 'text_slug', '')) <> '' then
        select t.id into v_text_id
          from public.texts as t
         where t.slug = btrim(v_row ->> 'text_slug');
      end if;

      v_existing := null;
      if v_key is not null then
        select id into v_existing from public.exercises where code = v_key;
      end if;

      if v_existing is not null then
        update public.exercises set
          type              = (btrim(v_row ->> 'type'))::public.exercise_type,
          subject_code      = btrim(v_row ->> 'subject_code'),
          level_code        = btrim(v_row ->> 'level_code'),
          text_id           = v_text_id,
          content           = jsonb_set(coalesce(content, '{}'::jsonb), '{fr}',
                                jsonb_build_object(
                                  'prompt', btrim(v_row ->> 'prompt_fr'),
                                  'choices', v_choices,
                                  'explanation', btrim(v_row ->> 'explanation_fr')
                                )),
          correct_choice_id = v_ids[v_correct]
         where id = v_existing;
        v_updated := v_updated + 1;
      else
        -- Sans code dans le fichier, la base en pose un : l'export suivant le
        -- rendra, et l'aller-retour tiendra dès la deuxième fois.
        v_code := v_key;
        insert into public.exercises (
          code, type, subject_code, level_code, text_id, content, correct_choice_id,
          status, created_by
        ) values (
          coalesce(v_code, 'ex-' || left(replace(extensions.gen_random_uuid()::text, '-', ''), 10)),
          (btrim(v_row ->> 'type'))::public.exercise_type,
          btrim(v_row ->> 'subject_code'),
          btrim(v_row ->> 'level_code'),
          v_text_id,
          jsonb_build_object('fr', jsonb_build_object(
            'prompt', btrim(v_row ->> 'prompt_fr'),
            'choices', v_choices,
            'explanation', btrim(v_row ->> 'explanation_fr')
          )),
          v_ids[v_correct],
          'draft',
          auth.uid()
        );
        v_created := v_created + 1;
      end if;
    end if;
  end loop;

  perform public.record_audit(
    'content_imported',
    p_kind,
    null,
    jsonb_build_object('created', v_created, 'updated', v_updated)
  );

  return jsonb_build_object(
    'rows', jsonb_array_length(p_rows),
    'created', v_created,
    'updated', v_updated,
    -- `imported` reste là : l'écran de la phase 3d le lit, et le total des
    -- deux est ce qu'il annonçait déjà.
    'imported', v_created + v_updated,
    'rejected', v_rejected
  );
end;
$fn$;

comment on function public.import_content is
  'Importe un tableau de contenu. Tout entre en brouillon et le statut d''un élément existant n''est jamais touché. Sans « mettre à jour l''existant », une clé déjà prise est refusée. Une leçon entre tout entière ou pas du tout.';

revoke execute on function public.import_content(text, jsonb, boolean) from public, anon;
grant execute on function public.import_content(text, jsonb, boolean) to authenticated;

-- ============================ 7. la bonne réponse, pour l'équipe seule
-- Jusqu'ici, la colonne « correct » sortait VIDE de l'export, et l'écran le
-- disait : `correct_choice_id` n'est pas lisible dans la table depuis l'audit
-- de la phase 2, parce qu'un enfant connecté pouvait y lire la réponse avant
-- de répondre. Conséquence : un fichier exporté ne pouvait pas être réimporté
-- sans que quelqu'un retape toutes les bonnes réponses à la main.
--
-- Cette fonction rend les réponses en UN appel, pour l'équipe éditoriale
-- seulement — et sous la forme que l'import attend : le RANG de la bonne
-- proposition (1 à 4), pas son identifiant. Le fichier ne porte donc toujours
-- aucune clé interne.
create or replace function public.staff_exercise_answers()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  select coalesce(jsonb_object_agg(e.id::text, rang.position), '{}'::jsonb)
    into v_result
    from public.exercises as e
    cross join lateral (
      select ordinalite::integer as position
        from jsonb_array_elements(coalesce(e.content #> '{fr,choices}', '[]'::jsonb))
             with ordinality as choix(valeur, ordinalite)
       where choix.valeur ->> 'id' = e.correct_choice_id
       limit 1
    ) as rang;

  return v_result;
end;
$fn$;

comment on function public.staff_exercise_answers is
  'Pour chaque exercice, le RANG de la bonne proposition (1 à 4), réservé à l''équipe éditoriale. Sert à remplir la colonne « correct » de l''export, pour que le fichier se réimporte tel quel.';

revoke execute on function public.staff_exercise_answers() from public, anon;
grant execute on function public.staff_exercise_answers() to authenticated;

-- ======================== 8. la photo du titre connaît la nouvelle colonne
-- `exercises.code` vient d'arriver, et `content_title_snapshot` préférait
-- jusqu'ici `slug` puis `code` à la consigne. Les lignes de journal des
-- exercices se mettraient donc à dire « ex-4b10c91cdf » là où elles disaient
-- la consigne — un identifiant de plus, c'est-à-dire le défaut n° 10 qui
-- revient par la porte de derrière.
--
-- L'ordre devient : ce qu'une personne reconnaît d'abord, les clés ensuite.
create or replace function public.content_title_snapshot(p_row jsonb)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select nullif(btrim(coalesce(
    nullif(btrim(coalesce(p_row -> 'title' ->> 'fr', '')), ''),
    -- Une question fréquente est désignée par sa question, une formule par son
    -- nom, un exercice par sa consigne : aucun des trois n'a de colonne
    -- `title`. La consigne est coupée à quatre-vingts caractères — c'est une
    -- légende de ligne, pas une lecture.
    nullif(btrim(coalesce(p_row -> 'question' ->> 'fr', '')), ''),
    nullif(btrim(coalesce(p_row -> 'name' ->> 'fr', '')), ''),
    nullif(left(btrim(coalesce(p_row #>> '{content,fr,prompt}', '')), 80), ''),
    nullif(btrim(coalesce(p_row ->> 'slug', '')), ''),
    nullif(btrim(coalesce(p_row ->> 'code', '')), ''),
    nullif(btrim(coalesce(p_row ->> 'key', '')), ''),
    ''
  )), '')
$fn$;

revoke execute on function public.content_title_snapshot(jsonb) from public, anon, authenticated;
