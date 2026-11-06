-- État du compte en UN appel : ce que l'interface a besoin de savoir pour
-- décider quel écran montrer.
--
-- Pourquoi une fonction et non quatre requêtes depuis Next.js : la décision
-- « cette famille doit-elle consentir, créer un code, choisir un enfant ? » est
-- une règle métier. Si Next.js l'assemble, iOS et Android l'assembleront
-- chacun à leur façon, et les trois finiront par divergier. Ici la base répond,
-- les clients affichent.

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
    'staff_role', public.current_staff_role()
  );
end;
$fn$;

comment on function public.account_state is
  'Ce que l''interface doit savoir pour choisir l''écran : consentement à jour, code parental défini, nombre d''enfants et limite. Aucune donnée d''un autre compte.';

revoke execute on function public.account_state() from public, anon, authenticated;
grant execute on function public.account_state() to authenticated;

-- --------------------------------------------------------------------------
-- Suppression du compte : même exigence de connexion récente que la
-- réinitialisation du code. Un enfant dans la session de son parent ne doit
-- pas pouvoir effacer la famille, et une session volée non plus.
create or replace function public.delete_account(p_parent_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_children_count integer;
  v_actor text;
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

  if not exists (select 1 from public.parents where id = p_parent_id) then
    raise exception 'Compte parent introuvable.' using errcode = 'no_data_found';
  end if;

  select count(*) into v_children_count from public.children where parent_id = p_parent_id;

  insert into public.account_deletion_events (children_count, deleted_by)
  values (v_children_count, v_actor);

  -- Une seule suppression : auth.users cascade vers parents, qui cascade vers
  -- children, consents, app_time_offsets et parent_pin_attempts.
  delete from auth.users where id = p_parent_id;
end;
$fn$;

comment on function public.delete_account is
  'Supprime le compte parent et toutes ses données (RGPD). Le parent doit s''être reconnecté depuis moins de 5 minutes (OL004) ; un admin n''y est pas soumis.';

revoke all on function public.delete_account(uuid) from public;
grant execute on function public.delete_account(uuid) to authenticated;
