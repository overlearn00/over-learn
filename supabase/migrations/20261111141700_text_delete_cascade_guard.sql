-- SUPPRIMER UN TEXTE EMPORTE SES QUESTIONS. IL FAUT DONC LES REGARDER.
--
-- Trouvé en relisant la correction du point 3 de l'audit. `exercises.text_id`
-- est déclaré `on delete cascade` depuis la phase 0 : supprimer un texte
-- supprime, SANS RIEN DIRE, tous les exercices qui s'y rattachent.
--
-- La garde ajoutée pour l'audit refusait déjà un texte dont une question avait
-- été répondue. Elle laissait passer le cas voisin : une question PUBLIÉE que
-- personne n'a encore ouverte. Le texte était un brouillon jamais publié, donc
-- supprimable — et la cascade emportait une question en ligne.
--
-- La règle devient celle qu'on applique déjà aux exercices eux-mêmes : un
-- texte ne part que si TOUT ce qui part avec lui pouvait partir. Une question
-- rattachée qui est elle-même un brouillon vierge ne retient rien ; toutes les
-- autres retiennent le texte.
--
-- C'est aussi pour cela que la règle est écrite une seule fois, dans
-- `exercise_is_blank` : « a déjà servi » doit vouloir dire la même chose pour
-- un exercice seul et pour un exercice emporté par son texte.

create or replace function public.content_delete_check(p_entity text, p_id uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_status public.content_status;
  v_attempts integer := 0;
  v_price text;
begin
  -- UNE FORMULE EST UNE AFFAIRE D'ADMINISTRATION. Un éditeur écrit le
  -- contenu ; il ne supprime pas un tarif, même sans prix Stripe.
  if p_entity = 'plan' then
    if not public.is_staff(array['admin']::public.staff_role[]) then
      raise exception 'Réservé à l''administration.' using errcode = 'OL033';
    end if;

    select stripe_price_id into v_price from public.plans where id = p_id;
    if not found then
      return 'élément introuvable';
    end if;
    if v_price is not null then
      return 'un tarif Stripe y est rattaché';
    end if;
    return null;
  end if;

  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if p_entity = 'exercise' then
    select status into v_status from public.exercises where id = p_id;
    select count(*)::integer into v_attempts
      from public.attempts where exercise_id = p_id;
  elsif p_entity = 'text' then
    select status into v_status from public.texts where id = p_id;
  elsif p_entity = 'lesson' then
    select status into v_status from public.lessons where id = p_id;
  elsif p_entity = 'faq_item' then
    select status into v_status from public.faq_items where id = p_id;
  else
    raise exception 'Type d''élément inconnu : %.', p_entity using errcode = 'OL035';
  end if;

  if v_status is null then
    return 'élément introuvable';
  end if;

  if v_status <> 'draft' then
    return 'il n''est pas en brouillon';
  end if;

  if public.content_was_published(p_entity, p_id::text) then
    return 'il a déjà été publié';
  end if;

  if v_attempts > 0 then
    return 'des élèves y ont déjà répondu';
  end if;

  /*
    LE TRAVAIL DES ENFANTS EST UNE TRACE À PART ENTIÈRE.

    Un statut et un journal disent ce que l'ÉQUIPE a fait. Ils ne disent pas
    qu'un enfant a lu ce texte hier. Une ressource avec de l'avancement de
    lecture n'est pas vierge : la supprimer effacerait cet avancement par
    cascade, et la page « Reprendre une ressource » d'un enfant perdrait sa
    place sans explication.
  */
  if p_entity in ('text', 'lesson') then
    if exists (
      select 1 from public.reading_progress as rp
       where rp.resource_type = p_entity and rp.resource_id = p_id
    ) then
      return 'un enfant l''a déjà lu';
    end if;
  end if;

  -- CE QUI PART AVEC LUI DOIT POUVOIR PARTIR. `exercises.text_id` est en
  -- cascade : une question rattachée disparaît avec son texte, qu'elle soit
  -- publiée ou répondue. On exige donc qu'elles soient toutes des brouillons
  -- vierges — la même définition que pour un exercice supprimé seul.
  if p_entity = 'text' then
    if exists (
      select 1
        from public.exercises as e
       where e.text_id = p_id
         and not public.exercise_is_blank(e.id)
    ) then
      return 'des questions qui s''y rattachent ont déjà servi';
    end if;
  end if;

  return null;
end;
$fn$;

comment on function public.content_delete_check is
  'Le motif qui empêche de supprimer un élément, ou NULL. Regarde le statut, le passé de publication, les tentatives, le travail de lecture des enfants, et ce que la suppression emporterait en cascade. Une formule est réservée à l''administration.';

revoke execute on function public.content_delete_check(text, uuid) from public, anon;
grant execute on function public.content_delete_check(text, uuid) to authenticated;

-- =================== le type figé se dit AUSSI à la validation d'un import
-- Suite du point 2 de l'audit. Le déclencheur refuse l'écriture, mais une
-- exception annule toute la transaction : un fichier de deux cents lignes dont
-- une seule change un type n'importait plus rien, et le message ne disait pas
-- laquelle. La ligne est donc refusée à la VALIDATION, comme les autres : elle
-- apparaît dans l'aperçu avec son numéro, et le reste du fichier passe.

create or replace function public.content_import_row_errors(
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

      /*
        LE TYPE D'UN EXERCICE QUI A SERVI EST FIGÉ, et il vaut mieux le dire
        ICI qu'au moment d'écrire.

        Le déclencheur `exercises_type_frozen` refuse l'écriture, et une
        exception annule TOUTE la transaction : un fichier de deux cents lignes
        dont une seule change un type n'importait plus rien, sans dire
        laquelle. Refusée à la validation, la ligne apparaît dans l'aperçu avec
        son numéro, et les cent quatre-vingt-dix-neuf autres passent.

        Le déclencheur reste : il tient les chemins qui ne passent pas par ici.
      */
      if v_code <> '' and p_update_existing then
        if exists (
          select 1
            from public.exercises as e
           where e.code = v_code
             and e.type::text is distinct from v_type
             and not public.exercise_is_blank(e.id)
        ) then
          v_errors := v_errors ||
            'le type de cet exercice ne peut plus changer : il a déjà été publié ou des élèves y ont déjà répondu'::text;
        end if;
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
