-- ============================================================================
-- UNE FAUTE DE FRAPPE DANS UN NOM DE TROU PASSAIT LA GARDE.
--
-- Demandé par l'audit de la PR 22.
--
-- Depuis la phase F, `ui_strings_validate_icu` refuse ce qui est mal FORMÉ :
-- accolades déséquilibrées, pluriel sans branche `other`, trou qui n'est pas un
-- nom simple. Mais `{prenon}` est parfaitement bien formé — et le formateur,
-- qui ne devine jamais, rend le bloc tel quel : l'enfant lit « Salut
-- {prenon} ». La garde de syntaxe ne pouvait pas l'attraper, parce que rien
-- dans le texte seul ne dit que le nom est faux.
--
-- CE QUI LE DIT, c'est le texte de RÉFÉRENCE. Un écran passe toujours les mêmes
-- variables à une clé, quelle que soit la langue :
--
--   * pour une langue AUTRE que le français, la référence est la valeur
--     FRANÇAISE de la même clé. Le français est la langue de référence du
--     produit (règle du projet : `fr` obligatoire, repli sur `fr`) ;
--   * pour une MODIFICATION du français, la référence est la valeur
--     PRÉCÉDENTE. Corriger un texte ne change pas ce que l'écran lui passe ;
--   * une clé française NEUVE n'a pas de référence, et passe. C'est le moment
--     où l'on DÉCIDE des noms, et la migration qui la livre est relue.
--
-- Un nom en trop est donc refusé (OL063), avec le nom fautif dans le message.
-- Un nom en MOINS ne l'est pas : une traduction a le droit de ne pas employer
-- une variable (« Bonjour » sans prénom reste une phrase juste), et le
-- formateur n'affiche rien de cassé dans ce cas.
--
-- LE NOM D'UN PLURIEL COMPTE COMME UN NOM. `{count, plural, …}` lit `count` :
-- une faute de frappe sur lui laisserait le bloc entier à l'écran, accolades
-- comprises — le pire des deux cas.
-- ============================================================================

-- ------------------------------------------- les noms employés par un texte
create or replace function public.icu_placeholder_names(p_value text)
returns text[]
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  -- Typé explicitement : `'{}'` seul est une chaîne, et plpgsql_check le dit.
  v_names text[] := '{}'::text[];
  v_i integer := 1;
  v_len integer := length(coalesce(p_value, ''));
  v_end integer;
  v_inner text;
  v_head text[];
  v_body text;
  v_branch_start integer;
  v_branch_end integer;
begin
  while v_i <= v_len loop
    if substr(p_value, v_i, 1) = '{' then
      v_end := public.icu_matching_brace(p_value, v_i);
      -- Accolade sans fermeture : la garde de syntaxe s'en occupe (OL061), on
      -- ne devine pas ici.
      exit when v_end = 0;

      v_inner := substr(p_value, v_i + 1, v_end - v_i - 1);
      v_head := regexp_match(v_inner, '^\s*(\w+)\s*,\s*(\w+)\s*,(.*)$');

      if v_head is null then
        if v_inner ~ '^\s*\w+\s*$' then
          v_names := v_names || btrim(v_inner);
        end if;
      else
        -- Le nom du pluriel, puis les trous des branches : `{count, plural,
        -- one {# page de {titre}} …}` emploie `count` ET `titre`.
        v_names := v_names || v_head[1];

        v_body := v_head[3];
        v_branch_start := position('{' in v_body);
        while v_branch_start > 0 loop
          v_branch_end := public.icu_matching_brace(v_body, v_branch_start);
          exit when v_branch_end = 0;
          v_names := v_names
            || public.icu_placeholder_names(
                 substr(v_body, v_branch_start + 1, v_branch_end - v_branch_start - 1)
               );
          v_body := substr(v_body, v_branch_end + 1);
          v_branch_start := position('{' in v_body);
        end loop;
      end if;

      v_i := v_end;
    end if;

    v_i := v_i + 1;
  end loop;

  -- Dédoublonnés et triés : l'ORDRE des trous dans une phrase change d'une
  -- langue à l'autre, et ce n'est pas une faute.
  return (select coalesce(array_agg(distinct n order by n), '{}') from unnest(v_names) as n);
end;
$fn$;

comment on function public.icu_placeholder_names is
  'Les noms de variables employés par un texte ICU, dédoublonnés et triés. Le nom d''un pluriel en fait partie.';

revoke execute on function public.icu_placeholder_names(text) from public, anon;
grant execute on function public.icu_placeholder_names(text) to authenticated;

-- ------------------------------------------------------------------- la garde
create or replace function public.ui_strings_validate_icu()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_reason text := public.icu_message_error(new.value);
  v_reference text[];
  v_name text;
begin
  -- 1. La FORME d'abord (phase F) : des accolades qu'on ne sait pas lire
  --    rendent la comparaison des noms sans objet.
  if v_reason = 'braces' then
    raise exception 'Le texte % (%) a des accolades déséquilibrées.', new.key, new.lang
      using errcode = 'OL061';
  elsif v_reason = 'plural' then
    raise exception 'Le pluriel du texte % (%) est incomplet : il faut une branche « other » et des sélecteurs connus.', new.key, new.lang
      using errcode = 'OL062';
  elsif v_reason is not null then
    raise exception 'Le texte % (%) contient un trou que le produit ne sait pas remplir.', new.key, new.lang
      using errcode = 'OL063';
  end if;

  -- 2. Les NOMS ensuite (audit de la PR 22), contre la référence.
  if new.lang <> 'fr' then
    select public.icu_placeholder_names(s.value)
      into v_reference
      from public.ui_strings as s
     where s.key = new.key and s.lang = 'fr';
  elsif tg_op = 'UPDATE' then
    v_reference := public.icu_placeholder_names(old.value);
  end if;

  -- Pas de référence : une clé française neuve, ou une traduction livrée avant
  -- son français. On ne refuse pas ce qu'on ne peut pas comparer.
  if v_reference is null then
    return new;
  end if;

  foreach v_name in array public.icu_placeholder_names(new.value) loop
    if not (v_name = any (v_reference)) then
      raise exception 'Le texte % (%) emploie le trou « % », que le français de cette clé ne connaît pas. Vérifiez l''orthographe : l''écran ne remplira pas ce nom, et les accolades s''afficheront.',
        new.key, new.lang, v_name
        using errcode = 'OL063';
    end if;
  end loop;

  return new;
end;
$fn$;

comment on function public.ui_strings_validate_icu is
  'Refuse un texte d''interface mal formé (OL061, OL062, OL063) ou qui emploie un nom de trou absent de sa référence française (OL063).';

revoke execute on function public.ui_strings_validate_icu() from public, anon, authenticated;

-- Le message affiché dit maintenant les DEUX cas. Mis à jour seulement si le
-- texte est encore celui de la phase F : un texte déjà corrigé par Aïda ne se
-- réécrit pas sous elle.
update public.ui_strings
   set value = 'Ce texte contient un trou que le produit ne sait pas remplir. Un trou est un seul mot entre accolades, sans espace ni accent, et il doit s''écrire exactement comme dans la version française de la même clé.'
 where key = 'error.OL063'
   and lang = 'fr'
   and value = 'Ce texte contient un trou que le produit ne sait pas remplir. Un trou est un seul mot entre accolades, sans espace ni accent : {prenom}.';

update public.ui_strings
   set value = 'This text contains a placeholder the product cannot fill. A placeholder is a single word in braces, no spaces, spelled exactly as in the French value of the same key.'
 where key = 'error.OL063'
   and lang = 'en'
   and value = 'This text contains a placeholder the product cannot fill. A placeholder is a single word in braces, no spaces: {firstName}.';

-- ------------------------- un exemple d'aide qui ne disait pas le même nom
-- `admin.strings.placeholders` MONTRE un trou en exemple : le français écrit
-- « {prenom} », l'anglais écrivait « {name} ». Les deux sont de la prose, mais
-- la règle ne peut pas faire la différence entre un exemple et un vrai trou —
-- et c'est tant mieux : elle attraperait sinon une vraie faute écrite dans une
-- phrase. L'exemple anglais prend donc le nom RÉEL employé par le produit, ce
-- qui est de toute façon plus juste : les variables du produit s'appellent
-- « prenom », pas « name ».
update public.ui_strings
   set value = 'Braces are values replaced by the application: {prenom} becomes a first name. Keep them as they are.'
 where key = 'admin.strings.placeholders'
   and lang = 'en'
   and value = 'Braces are values replaced by the application: {name} becomes a first name. Keep them as they are.';

-- ------------------------------------- le corpus existant passe-t-il la règle ?
-- Chaque traduction est comparée à son français. Une règle installée sans
-- vérifier l'existant laisse une base qui ne respecte pas sa propre règle — et
-- c'est exactement ce cas-là qui attrape une faute de frappe déjà livrée.
do $$
declare
  v_bad text;
begin
  select string_agg(format('%s/%s : %s', t.key, t.lang, t.extra), ', ')
    into v_bad
    from (
      select s.key,
             s.lang,
             array_to_string(
               array(
                 select n from unnest(public.icu_placeholder_names(s.value)) as n
                  where not (n = any (public.icu_placeholder_names(f.value)))
               ), ', '
             ) as extra
        from public.ui_strings as s
        join public.ui_strings as f on f.key = s.key and f.lang = 'fr'
       where s.lang <> 'fr'
    ) as t
   where t.extra <> '';

  if v_bad is not null then
    raise exception 'Des traductions déjà en base emploient un trou absent de leur version française : %', v_bad;
  end if;
end;
$$;
