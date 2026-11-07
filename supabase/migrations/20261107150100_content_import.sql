-- IMPORT ET EXPORT EN MASSE (phase 3d).
--
-- Pourquoi : saisir deux cents exercices un par un dans un formulaire web n'est
-- pas un travail, c'est une punition. Aïda prépare son contenu dans un tableur
-- — c'est là qu'elle relit, trie et corrige. L'administration doit donc savoir
-- recevoir un tableau.
--
-- DEUX PRINCIPES, et ils comptent plus que le code.
--
-- 1. ON VALIDE AVANT D'ÉCRIRE, LIGNE PAR LIGNE, ET ON REND UN RAPPORT. Un
--    import qui s'arrête à la première erreur oblige à recommencer deux cents
--    fois. Un import qui écrit « ce qui passe » sans rien dire laisse un
--    fichier à moitié entré, et plus personne ne sait où il en était.
--
-- 2. LA VALIDATION VIT EN BASE, PAS DANS LE TABLEUR NI DANS LE WEB. C'est la
--    même règle que partout : iOS et Android importeront un jour, et une
--    validation écrite en TypeScript ne serait appliquée que sur un client sur
--    trois. L'application découpe le fichier et rend des lignes JSON ; la base
--    dit lesquelles sont bonnes.
--
-- Les messages sont en FRANÇAIS et non en codes. Même raisonnement que le
-- motif de non-publication de la phase 3a : « ligne 42 : le niveau cm5
-- n'existe pas » se lit, `invalid_level_code` se traduit.

-- Tout import entre en BROUILLON, sans exception. Importer n'est pas publier :
-- deux cents lignes mises en ligne d'un coup sans relecture seraient le
-- contraire de ce que la phase 3a a mis en place.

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
      'type', 'subject_code', 'level_code', 'text_slug',
      'prompt_fr', 'choice_1', 'choice_2', 'choice_3', 'choice_4',
      'correct', 'explanation_fr'
    ]
    else null
  end
$fn$;

comment on function public.content_import_columns is
  'Colonnes attendues dans le tableau d''import. Sert aussi à construire le modèle à télécharger.';

revoke execute on function public.content_import_columns(text) from public, anon;
grant execute on function public.content_import_columns(text) to authenticated;

-- --------------------------------------------------- les erreurs d'une ligne
-- Rend un tableau de phrases. Vide = la ligne est bonne.
create or replace function public.content_import_row_errors(
  p_kind text,
  p_row jsonb,
  p_seen_slugs text[]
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
  v_subject text;
  v_level text;
  v_theme text;
  v_type text;
  v_text_slug text;
  v_correct integer;
  v_filled integer := 0;
  v_labels text[];
  v_index integer;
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
        'l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent';
    elsif exists (select 1 from public.texts as t where t.slug = v_slug) then
      v_errors := v_errors || format('l''identifiant « %s » est déjà pris par un texte existant', v_slug);
    elsif v_slug = any (p_seen_slugs) then
      -- Deux fois le même identifiant DANS LE FICHIER : la deuxième ligne
      -- échouerait à l'écriture, et le rapport doit le dire avant.
      v_errors := v_errors || format('l''identifiant « %s » apparaît deux fois dans le fichier', v_slug);
    end if;

    if not exists (select 1 from public.themes as th where th.slug = v_theme) then
      v_errors := v_errors || format('le thème « %s » n''existe pas', v_theme);
    end if;

    if length(btrim(coalesce(p_row ->> 'title_fr', ''))) = 0 then
      v_errors := v_errors || 'le titre français est vide';
    end if;

    if length(btrim(coalesce(p_row ->> 'body_fr', ''))) = 0 then
      v_errors := v_errors || 'le texte français est vide';
    end if;

    return v_errors;
  end if;

  -- -------------------------------------------------------------- exercice
  if p_kind = 'exercise' then
    v_type := btrim(coalesce(p_row ->> 'type', ''));
    v_text_slug := btrim(coalesce(p_row ->> 'text_slug', ''));

    if v_type not in ('reformulation', 'comprehension', 'positioning') then
      v_errors := v_errors ||
        format('le type « %s » est inconnu : reformulation, comprehension ou positioning', v_type);
    end if;

    if length(btrim(coalesce(p_row ->> 'prompt_fr', ''))) = 0 then
      v_errors := v_errors || 'la consigne française est vide';
    end if;

    -- L'explication est obligatoire : le produit vérifie la compréhension, et
    -- une bonne réponse sans explication n'apprend rien.
    if length(btrim(coalesce(p_row ->> 'explanation_fr', ''))) = 0 then
      v_errors := v_errors || 'l''explication française est vide';
    end if;

    v_labels := array[
      btrim(coalesce(p_row ->> 'choice_1', '')),
      btrim(coalesce(p_row ->> 'choice_2', '')),
      btrim(coalesce(p_row ->> 'choice_3', '')),
      btrim(coalesce(p_row ->> 'choice_4', ''))
    ];

    for v_index in 1..4 loop
      if length(v_labels[v_index]) > 0 then
        v_filled := v_filled + 1;
      end if;
    end loop;

    if v_filled < 2 then
      v_errors := v_errors || 'il faut au moins deux propositions';
    end if;

    begin
      v_correct := (btrim(coalesce(p_row ->> 'correct', '')))::integer;
    exception when others then
      v_correct := null;
    end;

    if v_correct is null or v_correct < 1 or v_correct > 4 then
      v_errors := v_errors || 'la colonne « correct » doit valoir 1, 2, 3 ou 4';
    elsif length(v_labels[v_correct]) = 0 then
      v_errors := v_errors ||
        format('la colonne « correct » désigne la proposition %s, qui est vide', v_correct);
    end if;

    if v_type = 'comprehension' then
      if v_text_slug = '' then
        v_errors := v_errors ||
          'un exercice de compréhension doit indiquer le texte auquel il se rattache';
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

  return array['type d''import inconnu'];
end;
$fn$;

revoke execute on function public.content_import_row_errors(text, jsonb, text[])
  from public, anon, authenticated;

-- ------------------------------------------------------- le rapport complet
create or replace function public.validate_content_import(p_kind text, p_rows jsonb)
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

  for v_row in select value from jsonb_array_elements(p_rows) loop
    -- La ligne 1 du fichier est l'en-tête : la première ligne de données est
    -- la 2. Le rapport doit désigner la ligne que la personne voit dans son
    -- tableur, pas un index de tableau.
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen);

    if p_kind = 'text' then
      v_seen := v_seen || btrim(coalesce(v_row ->> 'slug', ''));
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
  'Rapport ligne par ligne d''un import, SANS rien écrire. Les numéros de ligne sont ceux du tableur.';

revoke execute on function public.validate_content_import(text, jsonb) from public, anon;
grant execute on function public.validate_content_import(text, jsonb) to authenticated;

-- ------------------------------------------------------------- l'écriture
/**
 * IMPORT. Une fonction, donc UNE transaction : si la dernière ligne échoue
 * pour une raison qu'aucune validation n'avait vue, rien n'est entré. Mieux
 * vaut un import à refaire qu'un import à moitié fait.
 *
 * La validation est REJOUÉE ici, et ce n'est pas de la méfiance envers
 * l'écran : entre le rapport et l'import, un thème a pu être supprimé, ou un
 * identique a pu être créé par quelqu'un d'autre. Le rapport est une
 * photographie, l'écriture est un acte.
 */
create or replace function public.import_content(p_kind text, p_rows jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_line integer := 0;
  v_imported integer := 0;
  v_rejected jsonb := '[]'::jsonb;
  v_seen text[] := array[]::text[];
  v_labels text[];
  v_choices jsonb;
  v_correct integer;
  v_index integer;
  v_ids text[] := array['a', 'b', 'c', 'd'];
  v_rank integer;
  v_text_id uuid;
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

  for v_row in select value from jsonb_array_elements(p_rows) loop
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen);

    if array_length(v_errors, 1) is not null then
      v_rejected := v_rejected || jsonb_build_object(
        'line', v_line + 1,
        'errors', to_jsonb(v_errors)
      );
      continue;
    end if;

    if p_kind = 'text' then
      v_seen := v_seen || btrim(v_row ->> 'slug');

      insert into public.texts (
        slug, subject_code, level_code, theme_slug, title, body, status, created_by
      ) values (
        btrim(v_row ->> 'slug'),
        btrim(v_row ->> 'subject_code'),
        btrim(v_row ->> 'level_code'),
        btrim(v_row ->> 'theme_slug'),
        jsonb_build_object('fr', btrim(v_row ->> 'title_fr')),
        jsonb_build_object('fr', btrim(v_row ->> 'body_fr')),
        'draft',
        auth.uid()
      );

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

      -- Les propositions vides sont retirées, et les identifiants sont
      -- RECALCULÉS par position : si la proposition 2 est vide et la 3
      -- remplie, la 3 devient « b ». La bonne réponse suit le même
      -- décalage, sinon elle désignerait une proposition disparue.
      for v_index in 1..4 loop
        if length(v_labels[v_index]) > 0 then
          v_rank := v_rank + 1;
          v_choices := v_choices || jsonb_build_object(
            'id', v_ids[v_rank],
            'label', v_labels[v_index]
          );
          if v_index = v_correct then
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

      insert into public.exercises (
        type, subject_code, level_code, text_id, content, correct_choice_id,
        status, created_by
      ) values (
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
    end if;

    v_imported := v_imported + 1;
  end loop;

  perform public.record_audit(
    'content_imported',
    p_kind,
    v_imported::text,
    jsonb_build_object('imported', v_imported, 'rejected', jsonb_array_length(v_rejected))
  );

  return jsonb_build_object(
    'kind', p_kind,
    'imported', v_imported,
    'rejected', v_rejected
  );
end;
$fn$;

comment on function public.import_content is
  'Importe les lignes valides EN BROUILLON, en une seule transaction, et rend celles qui ont été refusées. Importer n''est pas publier.';

revoke execute on function public.import_content(text, jsonb) from public, anon;
grant execute on function public.import_content(text, jsonb) to authenticated;
