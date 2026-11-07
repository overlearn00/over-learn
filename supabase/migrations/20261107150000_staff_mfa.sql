-- DOUBLE FACTEUR OBLIGATOIRE POUR L'ÉQUIPE (phase 3d).
--
-- Ce que protège un compte d'équipe : le contenu que lisent des enfants, les
-- réglages du produit, les adresses des familles, et le droit de nommer
-- d'autres membres. Un mot de passe réutilisé suffisait à tout cela.
--
-- La décision est donc radicale, et c'est voulu : `is_staff()` ne rend VRAI que
-- si la session a franchi un second facteur (`aal2`). Comme toutes les
-- politiques RLS d'écriture du contenu, toutes les fonctions d'administration
-- et tous les écrans passent par elle, un membre d'équipe connecté avec son
-- seul mot de passe est traité exactement comme un parent : il ne voit aucun
-- brouillon, n'écrit rien, et n'ouvre aucun écran d'administration.
--
-- CE QUI RESTE AU PREMIER FACTEUR, et pourquoi :
--
--   `current_staff_role()` ne vérifie PAS l'`aal`. Sans cela, l'application ne
--   saurait pas qu'elle a affaire à un membre d'équipe et le renverrait vers
--   son espace parent — sans jamais lui proposer d'inscrire son second
--   facteur. Cette fonction ne donne aucun droit : elle rend à la personne son
--   propre rôle, ce qu'elle sait déjà.

create or replace function public.auth_assurance_level()
returns text
language sql
stable
set search_path = ''
as $fn$
  -- Absent du jeton (tests, migrations, appel hors session) : on suppose le
  -- niveau le plus BAS. Une valeur manquante ne doit jamais ouvrir une porte.
  select coalesce(auth.jwt() ->> 'aal', 'aal1')
$fn$;

comment on function public.auth_assurance_level is
  'Niveau d''assurance de la session : aal1 (mot de passe) ou aal2 (second facteur). Absent = aal1.';

-- Aucun privilège client, et un test le vérifie depuis la phase 0 : la liste
-- blanche des fonctions exécutables par `anon` est VIDE, volontairement. Les
-- fonctions SECURITY DEFINER qui l'appellent s'exécutent avec le rôle
-- propriétaire, donc elles n'ont besoin d'aucun privilège pour elle. Côté
-- client, le niveau d'assurance est lu dans `account_state()`.
revoke execute on function public.auth_assurance_level() from public, anon, authenticated;

-- Un facteur TOTP vérifié existe-t-il pour ce compte ? L'écran a besoin de le
-- savoir pour choisir entre « inscrivez un second facteur » et « entrez votre
-- code ». `auth.mfa_factors` n'est pas lisible par un client, d'où la fonction.
create or replace function public.has_verified_mfa_factor()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1 from auth.mfa_factors as f
     where f.user_id = auth.uid()
       and f.status = 'verified'
  )
$fn$;

comment on function public.has_verified_mfa_factor is
  'Vrai si le compte a déjà inscrit un second facteur vérifié. Sert à choisir l''écran, pas à donner un droit.';

-- Même raisonnement : `account_state()` rapporte déjà `has_mfa_factor`, et
-- l'écran de sécurité interroge GoTrue directement pour lister les facteurs.
revoke execute on function public.has_verified_mfa_factor() from public, anon, authenticated;

-- ===================================================== is_staff exige aal2
create or replace function public.is_staff(p_roles public.staff_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select public.auth_assurance_level() = 'aal2'
     and exists (
       select 1 from public.staff_members as s
        where s.user_id = auth.uid()
          and s.role = any (p_roles)
     )
$fn$;

comment on function public.is_staff is
  'Vrai si l''appelant a l''un de ces rôles ET a franchi un second facteur (aal2). Un mot de passe seul ne suffit pas pour l''équipe.';

-- ===================================================== l'état du compte le dit
-- Trois champs de plus, pour que l'écran sache quoi proposer au lieu de
-- renvoyer un membre d'équipe vers son espace parent sans explication.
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
    'max_children', public.app_setting_int('max_children_per_account', 6),
    'can_add_child', v_children < public.app_setting_int('max_children_per_account', 6),
    'staff_role', v_role,
    'aal', v_aal,
    -- Membre d'équipe connecté sans second facteur : l'écran doit l'emmener
    -- vers l'inscription ou la vérification, pas vers son espace parent.
    'staff_needs_mfa', v_role is not null and v_aal <> 'aal2',
    'has_mfa_factor', public.has_verified_mfa_factor()
  );
end;
$fn$;

revoke execute on function public.account_state() from public, anon, authenticated;
grant execute on function public.account_state() to authenticated;

-- =============================== le contrôle de publication redevient interne
-- Oubli de la phase 3a : `content_publish_blocker(text, jsonb)` était
-- exécutable par `authenticated`. Elle ne vérifie pas l'appelant — elle n'a pas
-- à le faire, puisqu'elle est censée être appelée par la garde de statut et par
-- `content_publish_check`, qui vérifient le rôle, eux.
--
-- Laissée ouverte, elle permettait à n'importe quel parent de sonder la base :
-- en passant un faux JSON portant un `text_id` ou un `theme_slug` deviné, le
-- motif rendu révélait si ce texte ou ce thème était publié. C'est peu — mais
-- c'est une fuite gratuite, et elle n'a aucune raison d'exister.
revoke execute on function public.content_publish_blocker(text, jsonb)
  from public, anon, authenticated;

comment on function public.content_publish_blocker is
  'Raison qui empêche de publier. INTERNE : les clients passent par content_publish_check, qui vérifie le rôle.';
