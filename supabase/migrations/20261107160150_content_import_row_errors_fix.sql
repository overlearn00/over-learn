-- CORRECTION : un message d'erreur d'import qui faisait TOMBER la validation.
--
-- LE DÉFAUT. Dans `content_import_row_errors`, un message était ajouté soit
-- par `format(...)`, soit par une chaîne écrite directement :
--
--     v_errors := v_errors || 'le titre français est vide';
--
-- La première forme marche, la seconde lève
-- « malformed array literal ». Raison : `||` est surchargé pour
-- `anyarray || anyelement` ET pour `anyarray || anyarray`. Avec une chaîne
-- NON TYPÉE, Postgres choisit la seconde et tente de lire le message comme un
-- littéral de tableau. `format()` rend un `text`, donc le problème ne se voit
-- jamais sur ces branches.
--
-- CE QUE CELA COÛTAIT. Un fichier dont le titre, le texte, la consigne ou
-- l'explication est vide — l'erreur la plus banale d'un import — ne rendait
-- pas un rapport mais une ERREUR, sans dire laquelle des lignes posait
-- problème. Les branches avec `format()`, elles, marchaient : l'écran
-- rapportait correctement une matière inconnue et plantait sur un titre vide.
--
-- CE QUI LE TROUVE. Un test pgTAP de la phase 4 qui valide deux lignes
-- quasiment vides. Les parcours de bout en bout de la phase 3d passaient parce
-- que leurs fichiers d'essai avaient tous un titre.
--
-- LA CORRECTION : chaque message littéral est typé explicitement (`::text`),
-- ce qui force la bonne surcharge. Le texte des messages ne change pas.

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
        ('l''identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent')::text;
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
      v_errors := v_errors || ('le titre français est vide')::text;
    end if;

    if length(btrim(coalesce(p_row ->> 'body_fr', ''))) = 0 then
      v_errors := v_errors || ('le texte français est vide')::text;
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
      v_errors := v_errors || ('la consigne française est vide')::text;
    end if;

    -- L'explication est obligatoire : le produit vérifie la compréhension, et
    -- une bonne réponse sans explication n'apprend rien.
    if length(btrim(coalesce(p_row ->> 'explanation_fr', ''))) = 0 then
      v_errors := v_errors || ('l''explication française est vide')::text;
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
      v_errors := v_errors || ('il faut au moins deux propositions')::text;
    end if;

    begin
      v_correct := (btrim(coalesce(p_row ->> 'correct', '')))::integer;
    exception when others then
      v_correct := null;
    end;

    if v_correct is null or v_correct < 1 or v_correct > 4 then
      v_errors := v_errors || ('la colonne « correct » doit valoir 1, 2, 3 ou 4')::text;
    elsif length(v_labels[v_correct]) = 0 then
      v_errors := v_errors ||
        format('la colonne « correct » désigne la proposition %s, qui est vide', v_correct);
    end if;

    if v_type = 'comprehension' then
      if v_text_slug = '' then
        v_errors := v_errors ||
          ('un exercice de compréhension doit indiquer le texte auquel il se rattache')::text;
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

