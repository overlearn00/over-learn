-- ============================================================================
-- UN PROFIL ENFANT SE LIT PAR UNE FONCTION QUI FILTRE ELLE-MÊME,
-- ET LES DEUX SUPPRESSIONS DE LA FAMILLE SE DEMANDENT AU CODE PARENTAL.
--
-- Lot 1 des trois PR de SQL qui précèdent le Swift (`docs/brief-sql-avant-swift.md`),
-- c'est-à-dire les PR candidates D et E du relevé I0
-- (`docs/ios/logique-a-deplacer.md`, S6 et S7), plus l'ajout d'Ibrahima :
-- le code parental sur les gestes destructeurs.
--
-- Quatre pièces, et une seule raison commune : ce qui décide doit décider
-- UNE fois, en base, pour le web, iOS et Android.
--
-- 1. `children_for_device()` et `child_for_device(id)` — la lecture des profils
--    de la famille. Le filtre `parent_id = auth.uid()` est DANS LE CORPS, pas
--    laissé à la RLS : `children_select_staff` laisse `admin` et `support` lire
--    tous les enfants du produit, et un compte à la fois famille et équipe —
--    c'est le cas d'Ibrahima et d'Aïda — s'est vu installer en mode enfant sur
--    le profil d'un inconnu (audit de la PR 18, point 3). Trois recopies du
--    filtre côté client, c'était trois occasions d'en oublier une.
--
-- 2. `delete_account` gagne le MOT DE CONFIRMATION. Il était comparé en
--    TypeScript, à la casse près — et la recette du 11 novembre 2026 a montré
--    ce que coûte une comparaison insensible à la casse : « supprimer » tapé en
--    minuscules pour éprouver le refus a supprimé le compte. Le mot attendu est
--    une ligne de `ui_strings` : la base l'a déjà, elle n'a pas à l'envoyer au
--    client pour qu'il décide.
--
-- 3. `delete_child` — nouvelle. Supprimer un profil devient un appel de
--    fonction qui vérifie lui-même la filiation.
--
-- 4. LE CODE PARENTAL SUR LES DEUX GESTES. Même garde, même comptage
--    d'échecs, même verrou de quinze minutes, pour les trois clients :
--    `verify_parent_pin` est appelée DANS la fonction qui supprime.
--
-- POURQUOI UN STATUT ET NON UNE EXCEPTION POUR LE CODE FAUX. C'est le point
-- délicat de cette migration, et il a déjà été payé deux fois
-- (20261106140200 sur `set_parent_pin`, 20261111140000 sur
-- `verify_parent_pin`) : lever une exception ANNULE la transaction, donc
-- l'échec que `verify_parent_pin` vient d'écrire. Le compteur resterait à
-- zéro, le verrou ne tomberait jamais, et on pourrait essayer les 10 000
-- codes. Les deux fonctions rendent donc `'ok' | 'wrong_pin' | 'locked'`, et
-- le RETURN laisse la transaction se valider. Les autres refus, eux, n'ont
-- rien à conserver : ils lèvent (OL004, OL067, OL068).
--
-- POURQUOI FERMER LA PORTE DIRECTE. Une garde posée dans une fonction ne vaut
-- que si la fonction est le seul chemin : tant qu'un client authentifié peut
-- faire `delete from children` par la RLS, il supprime un profil sans code.
-- Le privilège DELETE est donc retiré à `authenticated` et la politique
-- `children_owner_all` est découpée. Décision :
-- `docs/adr/0055-suppressions-de-la-famille-derriere-le-code-parental.md`.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. LA LECTURE DES PROFILS
--
-- `SECURITY INVOKER`, et c'est volontaire : une fonction privilégiée qui rend
-- un profil d'enfant est précisément ce qu'on ne veut pas écrire pour
-- contourner un filtre. La RLS reste donc la barrière ; la fonction ajoute le
-- filtre que la RLS seule ne porte pas.
--
-- `level_label` est rendu TEL QUEL (le JSONB par langue), comme le fait déjà
-- `content_coverage` : la langue d'affichage n'est pas celle du compte (le
-- cookie de langue passe devant, voir `apps/web/lib/i18n.ts`), donc c'est au
-- client de choisir sa traduction, avec le repli français du produit.
-- ---------------------------------------------------------------------------

create function public.children_for_device()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $fn$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', c.id,
        'first_name', c.first_name,
        'level_code', c.level_code,
        'level_label', l.label,
        'reading_preferences', c.reading_preferences
      )
      order by c.created_at
    ),
    '[]'::jsonb
  )
    from public.children as c
    left join public.school_levels as l on l.code = c.level_code
   where c.parent_id = auth.uid();
$fn$;

comment on function public.children_for_device is
  'Les profils enfants DE CE COMPTE, dans l''ordre de création. Le filtre parent_id = auth.uid() est dans le corps : la RLS seule laisse un compte d''équipe lire tous les enfants (children_select_staff). Rend [] sans session.';

revoke execute on function public.children_for_device() from public, anon, authenticated;
grant execute on function public.children_for_device() to authenticated;

create function public.child_for_device(p_child_id uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $fn$
  select jsonb_build_object(
           'id', c.id,
           'first_name', c.first_name,
           'level_code', c.level_code,
           'level_label', l.label,
           'reading_preferences', c.reading_preferences
         )
    from public.children as c
    left join public.school_levels as l on l.code = c.level_code
   where c.id = p_child_id
     and c.parent_id = auth.uid();
$fn$;

comment on function public.child_for_device is
  'Un profil enfant, ou null si ce profil n''appartient pas au compte appelant. Même filtre explicite que children_for_device : c''est ce qui a manqué à selectChildAction (audit de la PR 18, point 3).';

revoke execute on function public.child_for_device(uuid) from public, anon, authenticated;
grant execute on function public.child_for_device(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. LA PORTE DIRECTE SE FERME
--
-- `children_owner_all` était `for all` : elle couvrait aussi le DELETE. On la
-- découpe en trois politiques explicites, et on retire le privilège DELETE à
-- `authenticated`. Les deux ensemble, parce qu'ils ne protègent pas de la même
-- chose : le privilège ferme la table, les politiques disent ce qui reste
-- permis — et une politique `for all` qu'on garderait laisserait croire que le
-- DELETE est encore prévu.
--
-- CE QUI DÉPENDAIT DE CETTE POLITIQUE, vérifié avant de couper :
--   * le web ne supprime un enfant qu'en un endroit (`deleteChildAction`), qui
--     passe désormais par `delete_child` ;
--   * aucun écran d'administration ne supprime d'enfant : les comptes d'équipe
--     n'ont que `children_select_staff`, en lecture ;
--   * `delete_account` efface `auth.users`, et la cascade des clés étrangères
--     ne passe ni par la RLS ni par les privilèges ;
--   * le seed et les tests pgTAP écrivent en `postgres` (ou avec la clé de
--     service), qui garde ses privilèges ;
--   * `supabase/tests/92_attempts_and_themes.sql` supprime bien un enfant
--     directement, mais après `set local role postgres`.
-- ---------------------------------------------------------------------------

drop policy children_owner_all on public.children;

create policy children_owner_select on public.children
  for select to authenticated using (parent_id = auth.uid());
create policy children_owner_insert on public.children
  for insert to authenticated with check (parent_id = auth.uid());
create policy children_owner_update on public.children
  for update to authenticated
  using (parent_id = auth.uid())
  with check (parent_id = auth.uid());

revoke delete on public.children from authenticated;

-- ---------------------------------------------------------------------------
-- 3. SUPPRIMER UN PROFIL ENFANT
--
-- `SECURITY DEFINER` parce que la table est désormais fermée au DELETE : la
-- fonction est le seul chemin, et elle vérifie la filiation elle-même.
-- `set search_path = ''` et noms qualifiés, comme toute fonction privilégiée
-- du projet.
--
-- Le code parental est demandé même si l'espace parent est déjà déverrouillé
-- côté web : le verrou d'écran est un état d'APPAREIL (ADR 0012, ADR 0050),
-- que la base ne connaît pas et ne doit pas connaître. La garde qui compte est
-- ici, et elle est la même pour les trois clients.
-- ---------------------------------------------------------------------------

create function public.delete_child(p_child_id uuid, p_pin text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_status text;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  -- La filiation d'abord : un identifiant étranger ne doit pas même faire
  -- compter un essai de code sur le compte de l'appelant.
  if not exists (
    select 1 from public.children where id = p_child_id and parent_id = v_uid
  ) then
    raise exception 'Ce profil enfant n''appartient pas à ce compte.'
      using errcode = 'OL067';
  end if;

  -- Un compte qui possède un enfant a forcément un code : le trigger
  -- `children_require_onboarding` refuse la création sans lui (OL006). Le cas
  -- « aucun code défini », pour lequel `verify_parent_pin` rend 'ok', ne peut
  -- donc pas se présenter ici — et s'il se présentait un jour, il voudrait
  -- dire que le compte n'a pas de code à opposer, pas qu'on le contourne.
  v_status := public.verify_parent_pin(coalesce(p_pin, ''));
  if v_status <> 'ok' then
    -- RETURN et non RAISE : l'échec que verify_parent_pin vient d'écrire doit
    -- survivre à l'appel.
    return case when v_status = 'locked' then 'locked' else 'wrong_pin' end;
  end if;

  delete from public.children where id = p_child_id and parent_id = v_uid;

  return 'ok';
end;
$fn$;

comment on function public.delete_child is
  'Supprime un profil enfant du compte appelant. Rend ok, wrong_pin ou locked : un code faux ne lève pas d''exception, pour que le comptage des échecs survive. Lève OL067 si le profil n''est pas celui du compte, OL001 si le verrou du code était déjà actif.';

revoke execute on function public.delete_child(uuid, text) from public, anon, authenticated;
grant execute on function public.delete_child(uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. SUPPRIMER LE COMPTE : LE MOT RECOPIÉ, PUIS LE CODE PARENTAL
--
-- Le type de retour change (void → text) : CREATE OR REPLACE ne le permet pas,
-- d'où le DROP. Les trois gardes existantes sont conservées telles quelles,
-- `require_fresh_login(300)` / OL004 comprise, et elles passent AVANT le code
-- parental : une connexion trop ancienne ne doit pas faire compter un essai.
--
-- LE CHEMIN ÉQUIPE N'EST PAS SOUMIS AU CODE. Un administrateur n'a pas le code
-- parental de la famille qu'il supprime — c'est tout l'intérêt d'un code
-- parental. Il reste soumis au mot de confirmation, qui est une garde contre le
-- geste accidentel et vaut pour lui aussi, et sa suppression est tracée
-- (`deleted_by = 'admin'`).
-- ---------------------------------------------------------------------------

drop function public.delete_account(uuid);

create function public.delete_account(
  p_parent_id uuid,
  p_confirmation text default null,
  p_pin text default null
)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_children_count integer;
  v_actor text;
  v_locale text;
  v_expected text;
  v_status text;
begin
  if auth.uid() = p_parent_id then
    v_actor := 'parent';
    -- Lève OL004 si la connexion a plus de cinq minutes.
    perform public.require_fresh_login(300);
  elsif public.is_staff(array['admin']::public.staff_role[]) then
    v_actor := 'admin';
  else
    raise exception 'Suppression de compte non autorisée.' using errcode = 'insufficient_privilege';
  end if;

  select locale into v_locale from public.parents where id = p_parent_id;

  if not found then
    raise exception 'Compte parent introuvable.' using errcode = 'no_data_found';
  end if;

  /*
    LE MOT ATTENDU VIENT DE LA BASE, DANS LA LANGUE DU COMPTE.

    Comparaison EXACTE, casse comprise : tout l'intérêt d'un mot à recopier est
    d'exiger un geste délibéré, et accepter autre chose que ce que l'écran
    affiche vide la garde de son sens. Seuls les blancs de bord sont ignorés —
    un espace collé par un clavier de téléphone n'est pas une hésitation.

    Repli sur le français si la langue du compte n'a pas la clé : c'est la règle
    d'i18n du produit (`fr` obligatoire, repli `fr`). Si même le français
    manque, on refuse : une garde sans mot attendu n'est pas une garde.

    ET LE MOT ATTENDU DOIT ÊTRE UN MOT (audit de la PR 32). `ui_strings` est une
    table qu'Aïda modifie depuis l'administration : un jour, `settings.delete.keyword`
    peut être vidé ou raccourci à une lettre. Un mot attendu vide ferait
    comparer `'' <> ''`, donc FAUX, donc un champ vide suffirait à supprimer le
    compte — sur le geste le plus irréversible du produit. Un mot d'une ou deux
    lettres n'est pas davantage un geste délibéré.

    La table a déjà sa propre garde (`ui_strings_value_not_blank`, qui refuse
    une valeur vide à l'écriture), et c'est tant mieux : celle-ci est la seconde
    couche, celle qui tient si la première saute. Trois caractères au minimum,
    mesurés APRÈS `btrim` — une valeur faite d'espaces ne vaut pas mieux qu'une
    valeur vide.

    Le `btrim` est posé sur le mot attendu AUSSI, et non sur la seule saisie :
    sinon un mot enregistré avec un espace de bord ne pourrait plus jamais être
    recopié, et la suppression deviendrait impossible pour ce compte.
  */
  select value into v_expected
    from public.ui_strings
   where key = 'settings.delete.keyword' and lang = coalesce(v_locale, 'fr');

  if v_expected is null then
    select value into v_expected
      from public.ui_strings
     where key = 'settings.delete.keyword' and lang = 'fr';
  end if;

  v_expected := btrim(coalesce(v_expected, ''));

  if length(v_expected) < 3 or btrim(coalesce(p_confirmation, '')) <> v_expected then
    raise exception 'Le mot de confirmation ne correspond pas.' using errcode = 'OL068';
  end if;

  if v_actor = 'parent' then
    v_status := public.verify_parent_pin(coalesce(p_pin, ''));
    if v_status <> 'ok' then
      -- RETURN et non RAISE : voir delete_child.
      return case when v_status = 'locked' then 'locked' else 'wrong_pin' end;
    end if;
  end if;

  select count(*) into v_children_count from public.children where parent_id = p_parent_id;

  insert into public.account_deletion_events (children_count, deleted_by)
  values (v_children_count, v_actor);

  -- Une seule suppression : auth.users cascade vers parents, qui cascade vers
  -- children, consents, app_time_offsets et parent_pin_attempts.
  delete from auth.users where id = p_parent_id;

  return 'ok';
end;
$fn$;

comment on function public.delete_account is
  'Supprime le compte parent et toutes ses données (RGPD). Trois gardes en base : connexion de moins de 5 minutes (OL004), mot de confirmation de ui_strings dans la langue du compte — refusé aussi si ce mot attendu fait moins de trois caractères (OL068) —, puis code parental. Rend ok, wrong_pin ou locked — un code faux ne lève pas, pour que le comptage des échecs survive. Un admin n''est soumis ni à la fraîcheur de connexion ni au code parental, mais bien au mot de confirmation.';

revoke execute on function public.delete_account(uuid, text, text) from public, anon, authenticated;
grant execute on function public.delete_account(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. LES TEXTES
--
-- Deux refus neufs, donc deux codes neufs (OL066 était le dernier pris), et
-- deux libellés d'écran. Un code faux, lui, n'a pas de code : il revient en
-- statut, et l'écran réemploie `pin.gate.wrong` et `error.OL001` — les mêmes
-- phrases qu'à la porte du code, pour la même situation.
--
-- `settings.delete.step2Word` remplace `settings.delete.step2` à l'écran. La
-- raison est fine mais réelle : l'ancien libellé portait le mot « SUPPRIMER »
-- dans sa phrase, donc dans la langue d'AFFICHAGE, alors que la base attend
-- désormais le mot de la langue du COMPTE. Les deux divergent dès qu'un parent
-- change de langue sans changer son compte, et l'écran aurait demandé un mot
-- que la base refuse. Avec un trou, l'écran nomme toujours le mot attendu.
-- ---------------------------------------------------------------------------

insert into public.ui_strings (key, lang, value, context) values

  ('error.OL067', 'fr', 'Ce profil n''est pas celui de votre compte.',
   'Refus de delete_child : le profil demandé appartient à une autre famille'),
  ('error.OL067', 'en', 'This profile does not belong to your account.',
   'delete_child refusal: the requested profile belongs to another family'),

  ('error.OL068', 'fr', 'Le mot de confirmation ne correspond pas.',
   'Refus de delete_account : le mot recopié n''est pas celui attendu, casse comprise'),
  ('error.OL068', 'en', 'The confirmation word does not match.',
   'delete_account refusal: the typed word is not the expected one, case included'),

  ('settings.delete.step2Word', 'fr', 'Pour confirmer, saisissez {word}',
   'Libellé du champ de confirmation ; {word} est le mot attendu, dans la langue du compte'),
  ('settings.delete.step2Word', 'en', 'To confirm, type {word}',
   'Confirmation field label; {word} is the expected word, in the account language'),

  ('delete.pin.hint', 'fr', 'Le code parental confirme que c''est bien un adulte qui supprime.',
   'Aide sous le champ de code parental des deux formulaires de suppression'),
  ('delete.pin.hint', 'en', 'The parental code confirms that an adult is doing the deleting.',
   'Hint under the parental code field of both deletion forms');
