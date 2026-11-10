-- ============================================================================
-- LA SYNTAXE D'UN TEXTE D'INTERFACE EST VÉRIFIÉE À L'ÉCRITURE.
--
-- Demandé par l'audit de la PR 19, reporté à la phase F.
--
-- Depuis la PR 19, un texte peut porter un pluriel au format ICU :
--
--   {count, plural, one {# question} other {# questions}}
--
-- Le formateur (`packages/i18n/src/message.ts`) ne devine jamais : devant une
-- accolade orpheline, une branche `other` absente ou un sélecteur qu'il ne
-- connaît pas, il rend le texte TEL QUEL. C'est le bon choix — un trou visible
-- vaut mieux qu'un nombre inventé — mais cela veut dire qu'une accolade
-- oubliée en administration s'affiche sur l'écran d'un enfant, avec ses
-- accolades.
--
-- POURQUOI EN BASE, ET PAS DANS L'ÉCRAN. Un `ui_string` s'écrit depuis
-- l'administration, depuis un import CSV, depuis une migration, et demain
-- depuis iOS ou Android. Une règle écrite dans Next.js ne tiendrait qu'une de
-- ces portes. Écrite ici, elle les tient toutes — c'est la règle du projet :
-- la logique vit dans Postgres.
--
-- CE QUI EST REFUSÉ, et rien de plus :
--   * OL061 — accolades déséquilibrées (une ouvrante sans fermante, ou
--     l'inverse) ;
--   * OL062 — un pluriel sans branche `other`, sans aucune branche, ou avec un
--     sélecteur inconnu (`autre`, `plurial`, `offset:1`…) ;
--   * OL063 — un trou qui n'est pas un nom simple (`{prénom du parent}`), ou un
--     format que le formateur n'implémente pas (`select`, `selectordinal`).
--
-- CE QUI RESTE AUTORISÉ : un texte sans accolade (l'immense majorité), un trou
-- simple `{date}`, un pluriel bien formé, des trous imbriqués dans une branche.
--
-- La validation est écrite en SQL pur, donc rejouable sur une ligne existante :
-- la fin du fichier passe tout le corpus au crible et ÉCHOUE si une ligne est
-- déjà fautive. Une migration qui installe une règle sans vérifier l'existant
-- laisse une base qui ne respecte pas sa propre règle.
-- ============================================================================

-- ------------------------------------------------- l'accolade qui en ferme une
create or replace function public.icu_matching_brace(p_text text, p_start integer)
returns integer
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_depth integer := 0;
  v_i integer := p_start;
  v_ch text;
begin
  while v_i <= length(p_text) loop
    v_ch := substr(p_text, v_i, 1);
    if v_ch = '{' then
      v_depth := v_depth + 1;
    elsif v_ch = '}' then
      v_depth := v_depth - 1;
      if v_depth = 0 then
        return v_i;
      end if;
    end if;
    v_i := v_i + 1;
  end loop;

  -- Zéro : aucune fermeture. Jamais un indice valide, donc pas de confusion
  -- possible avec une position.
  return 0;
end;
$fn$;

comment on function public.icu_matching_brace is
  'Indice de l''accolade fermante qui répond à celle de p_start, ou 0 si elle manque.';

-- ------------------------------------------------------------- un bloc {…}
-- Rend NULL si le bloc est valide, sinon le motif du refus (`braces`,
-- `plural`, `placeholder`).
create or replace function public.icu_block_error(p_inner text)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_head text[];
  v_body text;
  v_i integer := 1;
  v_len integer;
  v_start integer;
  v_end integer;
  v_selector text;
  v_branch text;
  v_reason text;
  v_branches integer := 0;
  v_has_other boolean := false;
begin
  v_head := regexp_match(p_inner, '^\s*(\w+)\s*,\s*(\w+)\s*,(.*)$');

  -- Pas de virgule : c'est un trou simple. Seul un NOM est accepté — un
  -- `{prénom du parent}` ne serait pas remplacé et s'afficherait tel quel.
  if v_head is null then
    if p_inner ~ '^\s*\w+\s*$' then
      return null;
    end if;
    return 'placeholder';
  end if;

  -- `select` et `selectordinal` sont du vrai ICU, mais le formateur ne les
  -- implémente pas : les accepter ici, c'est les laisser s'afficher bruts.
  if v_head[2] <> 'plural' then
    return 'placeholder';
  end if;

  v_body := v_head[3];
  v_len := length(v_body);

  while v_i <= v_len loop
    while v_i <= v_len and substr(v_body, v_i, 1) ~ '\s' loop
      v_i := v_i + 1;
    end loop;
    exit when v_i > v_len;

    v_start := v_i;
    while v_i <= v_len and substr(v_body, v_i, 1) <> '{' and substr(v_body, v_i, 1) !~ '\s' loop
      v_i := v_i + 1;
    end loop;
    v_selector := substr(v_body, v_start, v_i - v_start);

    while v_i <= v_len and substr(v_body, v_i, 1) ~ '\s' loop
      v_i := v_i + 1;
    end loop;

    -- Un sélecteur sans corps : `one` tout seul, ou `other` suivi de rien.
    if v_i > v_len or substr(v_body, v_i, 1) <> '{' then
      return 'plural';
    end if;

    v_end := public.icu_matching_brace(v_body, v_i);
    if v_end = 0 then
      return 'braces';
    end if;

    -- Les catégories d'`Intl.PluralRules` (une langue peut en réclamer six) et
    -- la valeur exacte `=N`. Rien d'autre : le formateur ne saurait pas
    -- choisir.
    if v_selector !~ '^(=[0-9]+|zero|one|two|few|many|other)$' then
      return 'plural';
    end if;
    if v_selector = 'other' then
      v_has_other := true;
    end if;

    v_branch := substr(v_body, v_i + 1, v_end - v_i - 1);
    v_reason := public.icu_message_error(v_branch);
    if v_reason is not null then
      return v_reason;
    end if;

    v_branches := v_branches + 1;
    v_i := v_end + 1;
  end loop;

  -- Sans `other`, le formateur n'a pas de branche de repli : il rend le bloc
  -- entier, accolades comprises.
  if v_branches = 0 or not v_has_other then
    return 'plural';
  end if;

  return null;
end;
$fn$;

comment on function public.icu_block_error is
  'Motif de refus d''un bloc ICU ({nom} ou {nom, plural, …}), ou NULL s''il est valide.';

-- ------------------------------------------------------------- le texte entier
create or replace function public.icu_message_error(p_value text)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_i integer := 1;
  v_len integer := length(coalesce(p_value, ''));
  v_ch text;
  v_end integer;
  v_reason text;
begin
  -- Le cas de loin le plus fréquent : aucun trou, rien à vérifier.
  if position('{' in coalesce(p_value, '')) = 0 then
    if position('}' in coalesce(p_value, '')) > 0 then
      return 'braces';
    end if;
    return null;
  end if;

  while v_i <= v_len loop
    v_ch := substr(p_value, v_i, 1);

    if v_ch = '{' then
      v_end := public.icu_matching_brace(p_value, v_i);
      if v_end = 0 then
        return 'braces';
      end if;

      v_reason := public.icu_block_error(substr(p_value, v_i + 1, v_end - v_i - 1));
      if v_reason is not null then
        return v_reason;
      end if;

      v_i := v_end;
    elsif v_ch = '}' then
      -- Une fermante rencontrée hors d'un bloc : il manque son ouvrante.
      return 'braces';
    end if;

    v_i := v_i + 1;
  end loop;

  return null;
end;
$fn$;

comment on function public.icu_message_error is
  'Motif de refus d''un texte d''interface (braces, plural, placeholder), ou NULL s''il est valide.';

-- Lecture pure, sans accès aux tables : utile à l'administration pour prévenir
-- avant l'enregistrement, donc exécutable par un membre d'équipe connecté.
--
-- LE `revoke` D'ABORD, ET IL N'EST PAS DÉCORATIF. Les privilèges par défaut de
-- Supabase donnent EXECUTE à PUBLIC sur toute fonction créée : accorder à
-- `authenticated` sans retirer à PUBLIC laisserait un visiteur anonyme appeler
-- ces fonctions. Un test pgTAP (`50_privileges.sql`) l'interdit pour toute
-- fonction de `public`, et il a attrapé ces trois-là.
revoke execute on function public.icu_matching_brace(text, integer) from public, anon;
revoke execute on function public.icu_block_error(text) from public, anon;
revoke execute on function public.icu_message_error(text) from public, anon;

grant execute on function public.icu_matching_brace(text, integer) to authenticated;
grant execute on function public.icu_block_error(text) to authenticated;
grant execute on function public.icu_message_error(text) to authenticated;

-- ------------------------------------------------------------------- la garde
create or replace function public.ui_strings_validate_icu()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_reason text := public.icu_message_error(new.value);
begin
  if v_reason is null then
    return new;
  end if;

  if v_reason = 'braces' then
    raise exception 'Le texte % (%) a des accolades déséquilibrées.', new.key, new.lang
      using errcode = 'OL061';
  elsif v_reason = 'plural' then
    raise exception 'Le pluriel du texte % (%) est incomplet : il faut une branche « other » et des sélecteurs connus.', new.key, new.lang
      using errcode = 'OL062';
  end if;

  raise exception 'Le texte % (%) contient un trou que le produit ne sait pas remplir.', new.key, new.lang
    using errcode = 'OL063';
end;
$fn$;

comment on function public.ui_strings_validate_icu is
  'Refuse un texte d''interface dont la syntaxe ICU s''afficherait brute (OL061, OL062, OL063).';

revoke execute on function public.ui_strings_validate_icu() from public, anon, authenticated;

create trigger ui_strings_validate_icu
  before insert or update of value on public.ui_strings
  for each row execute function public.ui_strings_validate_icu();

-- ------------------------------------------------- le corpus existant au crible
do $$
declare
  v_bad text;
begin
  select string_agg(format('%s/%s (%s)', key, lang, public.icu_message_error(value)), ', ')
    into v_bad
    from public.ui_strings
   where public.icu_message_error(value) is not null;

  if v_bad is not null then
    raise exception 'Des textes d''interface déjà en base ne passent pas la nouvelle règle : %', v_bad;
  end if;
end;
$$;
