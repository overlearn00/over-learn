-- UN SEUL CHIFFRE POUR LA LIMITE D'ENFANTS.
--
-- Défaut relevé à la recette manuelle du 11 novembre 2026 (n° 3). Le site
-- promettait « jusqu'à 2 enfants », l'écran d'abonnement aussi — et la base en
-- acceptait SIX. Deux réglages vivaient côte à côte :
--
--   * `max_children_per_account` (6) : la vraie limite, celle que le trigger
--     `children_limit_guard` applique à l'écriture ;
--   * `subscription_tier_child_count` (2) : un nombre d'affichage, lu par la
--     page d'accueil et par l'écran d'abonnement.
--
-- Rien ne reliait les deux. La promesse était donc cosmétique : un parent
-- pouvait créer un troisième, un quatrième, un sixième profil sans que rien ne
-- l'arrête. Et le jour où l'offre changerait, il aurait fallu penser à changer
-- les deux — ce qui, par construction, finit par ne pas arriver.
--
-- CE QUI RESTE : `max_children_per_account`, posé à 2.
-- CE QUI DISPARAÎT : `subscription_tier_child_count`, effacé pour qu'on ne
-- puisse pas le régler en croyant changer quelque chose.
--
-- Le chiffre reste un RÉGLAGE : passer l'offre à trois enfants se fait depuis
-- l'administration, sans migration et sans déploiement. C'est la règle du
-- projet — une décision de produit est réglable, pas gravée.

-- --------------------------------------------------------- la valeur décidée
-- Gardé sur l'ancienne valeur : si quelqu'un a déjà réglé ce nombre à la main
-- depuis l'administration, c'est sa décision, et elle passe avant celle-ci.
update public.app_settings
   set value = '2'::jsonb
 where key = 'max_children_per_account'
   and value = '6'::jsonb;

update public.app_settings
   set description = 'Nombre de profils enfants inclus dans un compte. Appliqué à la création par la base, et annoncé tel quel sur le site et sur l''écran d''abonnement.'
 where key = 'max_children_per_account';

-- Le doublon s'en va. Aucune fonction ne le lit plus après cette migration.
delete from public.app_settings where key = 'subscription_tier_child_count';

-- ------------------------------------------------ les trois lecteurs alignés
-- Le repli passe de 6 à 2 partout. Il ne sert que si la ligne de réglage
-- disparaissait, mais un repli qui contredit la valeur décidée est un piège
-- qui attend son jour.

create or replace function public.children_limit_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_max integer := public.app_setting_int('max_children_per_account', 2);
  v_count integer;
begin
  -- Verrou sur la ligne du parent : deux insertions simultanées ne doivent pas
  -- passer la limite chacune de son côté.
  perform 1 from public.parents where id = new.parent_id for update;

  select count(*) into v_count from public.children where parent_id = new.parent_id;

  if v_count >= v_max then
    raise exception 'Nombre maximal de profils enfants atteint (%).', v_max
      using errcode = 'OL002';
  end if;

  return new;
end;
$fn$;

comment on function public.children_limit_guard is
  'Refuse un profil enfant au-delà de app_settings.max_children_per_account (OL002). Verrouille la ligne parent pour tenir en concurrence.';

create or replace function public.account_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_parent record;
  v_children integer;
  v_terms text;
  v_privacy text;
  v_role public.staff_role;
  v_aal text := public.auth_assurance_level();
  v_max integer := public.app_setting_int('max_children_per_account', 2);
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  select display_name, locale, pin_hash is not null as has_pin, is_test_account
    into v_parent
    from public.parents
   where id = v_uid;

  if not found then
    raise exception 'Compte parent introuvable.' using errcode = 'no_data_found';
  end if;

  select count(*) into v_children from public.children where parent_id = v_uid;

  v_terms := public.current_legal_version('terms');
  v_privacy := public.current_legal_version('privacy');
  v_role := public.current_staff_role();

  return jsonb_build_object(
    'display_name', v_parent.display_name,
    'locale', v_parent.locale,
    'is_test_account', v_parent.is_test_account,
    'needs_consent', not public.consent_is_current(v_uid),
    'terms_version', v_terms,
    'privacy_version', v_privacy,
    'needs_pin', not v_parent.has_pin,
    'children_count', v_children,
    'max_children', v_max,
    'can_add_child', v_children < v_max,
    'staff_role', v_role,
    'aal', v_aal,
    -- Membre d'équipe connecté sans second facteur : l'écran doit l'emmener
    -- vers l'inscription ou la vérification, pas vers son espace parent.
    'staff_needs_mfa', v_role is not null and v_aal <> 'aal2',
    'has_mfa_factor', public.has_verified_mfa_factor()
  );
end;
$fn$;

comment on function public.account_state is
  'Ce que l''interface doit savoir pour choisir l''écran : consentement à jour, code parental défini, nombre d''enfants et limite. Aucune donnée d''un autre compte.';

revoke execute on function public.account_state() from public, anon, authenticated;
grant execute on function public.account_state() to authenticated;

-- `access_state` annonçait `tier_child_count`. La clé devient `max_children`,
-- le même nom que dans `account_state` : les deux parlent du même nombre, et
-- deux noms pour un chiffre finissent par devenir deux chiffres.
create or replace function public.access_state(p_parent_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid := coalesce(p_parent_id, auth.uid());
  v_created timestamptz;
  v_trial_days integer := public.app_setting_int('subscription_trial_days', 7);
  v_row public.subscriptions;
begin
  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Compte inconnu ou hors de cette session.' using errcode = 'OL010';
  end if;

  select created_at into v_created from public.parents where id = v_parent_id;
  select * into v_row from public.subscriptions where parent_id = v_parent_id;

  return jsonb_build_object(
    'has_access', public.has_active_access(v_parent_id),
    'status', coalesce(v_row.status::text, 'none'),
    'child_count', coalesce(v_row.child_count, 0),
    'current_period_end', v_row.current_period_end,
    'cancel_at', v_row.cancel_at,
    'price_lookup_key', v_row.price_lookup_key,
    -- Fin de l'essai, pour l'afficher sans la recalculer côté client.
    'trial_ends_at',
      case
        when v_row.parent_id is not null then null
        when v_trial_days > 0 and v_created is not null
          then v_created + make_interval(days => v_trial_days)
        else null
      end,
    'expiry_behavior', public.app_setting_text('subscription_expiry_behavior', 'read_only'),
    'max_children', public.app_setting_int('max_children_per_account', 2)
  );
end;
$fn$;

comment on function public.access_state is
  'Droit d''accès et de quoi l''expliquer à l''écran : statut, fin de période, fin d''essai, comportement à l''expiration, nombre d''enfants inclus.';

revoke execute on function public.access_state(uuid) from public, anon, authenticated;
grant execute on function public.access_state(uuid) to authenticated;
