-- LE FUSEAU DU COMPTE REMONTE À L'INTERFACE.
--
-- Pourquoi maintenant : la date de mise en ligne (`publish_at`) devient
-- réglable depuis le formulaire (recette du 11 novembre 2026, n° 11). Un champ
-- `datetime-local` ne porte AUCUN fuseau — le navigateur envoie « 2026-12-01
-- 08:00 » et rien d'autre. Il faut donc savoir dans quel fuseau lire ce que la
-- personne a écrit, sans quoi un exercice programmé pour 8 h du matin
-- paraîtrait à 9 h, ou à 3 h du matin pour un compte ailleurs.
--
-- La colonne `parents.timezone` existe depuis la phase 3 (Europe/Paris par
-- défaut) et sert déjà aux séries et à l'exercice du jour. Elle n'est PAS
-- lisible par le client : `20261106140000_parents_column_privileges.sql` a
-- restreint le privilège SELECT à cinq colonnes, et c'est très bien ainsi.
-- Elle passe donc par `account_state`, comme le reste de ce que l'écran doit
-- savoir.
--
-- Ce n'est pas une donnée sensible : c'est un fuseau horaire, déjà choisi par
-- la personne, et l'écran en a besoin pour ne pas lui mentir sur une heure.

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

  select display_name, locale, pin_hash is not null as has_pin, is_test_account, timezone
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
    'timezone', coalesce(v_parent.timezone, 'Europe/Paris'),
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
  'Ce que l''interface doit savoir pour choisir l''écran : consentement à jour, code parental défini, nombre d''enfants et limite, fuseau du compte. Aucune donnée d''un autre compte.';

revoke execute on function public.account_state() from public, anon, authenticated;
grant execute on function public.account_state() to authenticated;
