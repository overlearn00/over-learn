-- PLAFOND DE LIGNES À L'IMPORT (audit de la phase 3d).
--
-- `validate_content_import` et `import_content` sont reprises ICI, à
-- l'identique, avec SIX lignes de plus : le refus d'un fichier trop long. Une
-- migration ne se modifie jamais après coup — c'est la règle du `CLAUDE.md` —
-- donc les deux fonctions sont redéfinies plutôt que corrigées sur place.
--
-- POURQUOI UN PLAFOND. Les deux fonctions travaillent dans UNE transaction,
-- avec le fichier entier en mémoire sous forme de `jsonb`. Sans borne, la
-- limite est celle du serveur, découverte un jour de production. Le nombre est
-- un RÉGLAGE (`content_import_max_rows`, 2000 par défaut) : si deux mille
-- lignes se révèlent trop peu, cela se change depuis l'administration, sans
-- migration et sans déploiement.
--
-- Le plafond est posé dans LES DEUX fonctions, pas seulement dans l'écriture :
-- un rapport de validation sur dix mille lignes coûterait déjà ce qu'on veut
-- éviter, et l'écran doit pouvoir refuser avant de promettre un rapport.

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

  -- PLAFOND DE LIGNES. Ajouté en phase 4 : l'import tient dans UNE
  -- transaction, et un fichier de dix mille lignes n'est pas un import mais un
  -- incident. Le refus vient AVANT toute lecture de ligne, sinon on aurait
  -- déjà dépensé la mémoire qu'on voulait épargner.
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

  -- PLAFOND DE LIGNES. Ajouté en phase 4 : l'import tient dans UNE
  -- transaction, et un fichier de dix mille lignes n'est pas un import mais un
  -- incident. Le refus vient AVANT toute lecture de ligne, sinon on aurait
  -- déjà dépensé la mémoire qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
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
