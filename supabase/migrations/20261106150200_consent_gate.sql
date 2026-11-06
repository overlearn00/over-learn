-- Porte de consentement : rien n'est accessible avant acceptation des CGU et
-- de la politique de confidentialité, dans leurs versions publiées du moment.
--
-- Où vit la règle : en base. Le web, iOS et Android partagent ce backend ; une
-- vérification écrite dans Next.js ne protégerait qu'un client sur trois. La
-- preuve que la règle tient n'est donc pas « l'écran redirige », c'est
-- « la base refuse ».
--
-- Ce qu'elle garde : un profil enfant ne peut pas être créé sans consentement à
-- jour NI sans code parental. Les deux sont les conditions d'entrée dans le
-- produit, et ce sont les deux seules écritures qu'un parent fait avant de voir
-- un exercice.

-- --------------------------------------------- consentement à jour ou non
-- Sans privilège client : seuls les triggers et les fonctions ci-dessous
-- l'appellent. Un parent ne doit pas pouvoir sonder le consentement d'un autre.
create or replace function public.consent_is_current(p_parent_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
      from public.consents as c
     where c.parent_id = p_parent_id
       and c.terms_version = public.current_legal_version('terms')
       and c.privacy_version = public.current_legal_version('privacy')
  )
$fn$;

comment on function public.consent_is_current is
  'Vrai si ce parent a accepté les versions publiées DU MOMENT. Une nouvelle publication rend donc faux.';

revoke execute on function public.consent_is_current(uuid) from public, anon, authenticated;

-- --------------------------------------------------- enregistrer l'accord
-- Les versions sont passées par l'appelant et VÉRIFIÉES ici : un client qui
-- enverrait une vieille version (page restée ouverte pendant une publication)
-- doit être refusé, sinon la trace du consentement ne vaut rien.
create or replace function public.record_consent(
  p_terms_version text,
  p_privacy_version text
)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_terms text;
  v_privacy text;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  v_terms := public.current_legal_version('terms');
  v_privacy := public.current_legal_version('privacy');

  if v_terms is null or v_privacy is null then
    raise exception 'Aucun texte juridique publié : le consentement ne peut pas être recueilli.'
      using errcode = 'OL005';
  end if;

  if p_terms_version is distinct from v_terms
     or p_privacy_version is distinct from v_privacy then
    raise exception 'Version obsolète : recharger les textes avant d''accepter.'
      using errcode = 'OL005';
  end if;

  -- Heure applicative : la date de consentement est une donnée métier
  -- (point de départ du droit de rétractation, par exemple).
  insert into public.consents (parent_id, consented_at, terms_version, privacy_version)
  values (v_uid, public.app_now(v_uid), v_terms, v_privacy);

  return 'ok';
end;
$fn$;

comment on function public.record_consent is
  'Enregistre le consentement parental pour les versions courantes. Refuse une version obsolète (OL005). Chaque acceptation ajoute une ligne : rien n''est écrasé.';

revoke execute on function public.record_consent(text, text) from public, anon, authenticated;
grant execute on function public.record_consent(text, text) to authenticated;

-- ------------------------------------------- la règle appliquée aux écritures
-- Un profil enfant exige : consentement à jour ET code parental défini.
--
-- auth.uid() nul (migrations, seed, clé de service, webhook) : on laisse
-- passer. Ces chemins n'ont pas de parent connecté à qui demander un accord ;
-- la règle protège les CLIENTS, et les clients ont toujours une session.
create or replace function public.children_require_onboarding()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or public.is_staff(array['admin', 'support']::public.staff_role[]) then
    return new;
  end if;

  -- Écriture dans une AUTRE famille : on ne dit rien ici. La RLS la refuse une
  -- couche plus loin, avec son propre code (42501), et c'est le bon refus à
  -- observer. Un trigger qui parlerait d'abord masquerait la vraie barrière.
  if new.parent_id is distinct from v_uid then
    return new;
  end if;

  if not public.consent_is_current(new.parent_id) then
    raise exception 'Consentement parental requis avant la création d''un profil enfant.'
      using errcode = 'OL003';
  end if;

  if not exists (
    select 1 from public.parents where id = new.parent_id and pin_hash is not null
  ) then
    raise exception 'Code parental requis avant la création d''un profil enfant.'
      using errcode = 'OL006';
  end if;

  return new;
end;
$fn$;

comment on function public.children_require_onboarding is
  'Interdit la création d''un profil enfant sans consentement à jour (OL003) ni code parental (OL006). Ne s''applique pas sans session (migrations, seed, clé de service).';

create trigger children_require_onboarding
  before insert on public.children
  for each row execute function public.children_require_onboarding();

revoke execute on function public.children_require_onboarding() from public, anon, authenticated;
