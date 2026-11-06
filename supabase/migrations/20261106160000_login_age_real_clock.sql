-- Audit de la phase 1, points 3 et 4 : l'âge de la connexion et la date de
-- consentement se mesurent sur l'HORLOGE RÉELLE, et seule la trace
-- d'authentification du jeton fait foi.
--
-- Trois défauts corrigés ici.
--
-- 1. Le repli sur `iat` rendait la fenêtre de fraîcheur illusoire. `iat` est
--    l'émission du JETON, pas l'authentification : il est réécrit à chaque
--    rafraîchissement, c'est-à-dire au moins toutes les heures, sans que
--    personne n'ait saisi quoi que ce soit. Une session vieille de trois jours
--    présentait donc un `iat` de quelques minutes, et pouvait réinitialiser le
--    code parental ou supprimer le compte. On ne garde que `amr`, qui
--    horodate le moyen d'authentification lui-même. Méthode inconnue ou absente
--    : la fonction rend NULL, et l'appelant refuse (OL004).
--
-- 2. `oauth` rejoint les méthodes acceptées, avec son propre horodatage :
--    « Se connecter avec Apple » est prévu pour la version iOS, et une
--    connexion par ce chemin prouve la possession du compte aussi bien qu'un
--    mot de passe. Sans cette ligne, ces comptes n'auraient aucune sortie de
--    secours pour un code parental oublié.
--
-- 3. L'heure de comparaison passe de `app_now()` à `now()`. C'est l'exception
--    à la règle du projet, et elle est écrite dans l'ADR 0005 : `amr` est
--    horodaté par le serveur d'authentification sur l'horloge réelle. Comparer
--    une heure réelle à une heure décalée ne mesure rien — pire, un décalage
--    négatif sur un compte de test aurait élargi la fenêtre au lieu de la
--    resserrer. Même raisonnement pour `consents.consented_at` : c'est une date
--    opposable, le point de départ de délais légaux. Elle ne se simule pas.
--
-- Conséquence pour les tests : on ne vieillit plus une connexion en décalant
-- l'heure du compte, on écrit l'horodatage voulu dans `amr`. C'est plus direct,
-- et cela n'exige plus un compte de test.

create or replace function public.auth_login_age_seconds()
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_claims jsonb;
  v_ts numeric;
begin
  if v_uid is null then
    return null;
  end if;

  begin
    v_claims := current_setting('request.jwt.claims', true)::jsonb;
  exception
    when others then
      return null;
  end;

  if v_claims is null then
    return null;
  end if;

  -- `amr` : [{"method":"password","timestamp":1762400000}, ...]. On ne retient
  -- que les moyens qui prouvent la possession du compte. Le rafraîchissement
  -- d'un jeton n'y figure pas : une session laissée ouverte ne rajeunit pas.
  select max((entry ->> 'timestamp')::numeric)
    into v_ts
    from jsonb_array_elements(coalesce(v_claims -> 'amr', '[]'::jsonb)) as entry
   where entry ->> 'method' in (
     'password', 'otp', 'magiclink', 'recovery', 'email/signup', 'oauth'
   );

  -- Pas de trace exploitable : on ne devine pas. NULL veut dire « inconnu »,
  -- et l'appelant traite l'inconnu comme une connexion ancienne.
  if v_ts is null then
    return null;
  end if;

  return greatest(0, floor(extract(epoch from now()) - v_ts))::integer;
end;
$fn$;

comment on function public.auth_login_age_seconds is
  'Âge en secondes de la dernière authentification prouvant la possession du compte (claim amr, horloge réelle). NULL si inconnu : l''appelant doit alors refuser.';

-- --------------------------------------------------------------------------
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

  -- Horloge réelle, et non app_now : cette date est opposable. Elle fait foi
  -- devant la CNIL et fixe le départ de délais légaux ; un compte de test ne
  -- doit pas pouvoir la déplacer.
  insert into public.consents (parent_id, consented_at, terms_version, privacy_version)
  values (v_uid, now(), v_terms, v_privacy);

  return 'ok';
end;
$fn$;

comment on function public.record_consent is
  'Enregistre le consentement parental pour les versions courantes, horodaté sur l''horloge réelle. Refuse une version obsolète (OL005). Chaque acceptation ajoute une ligne.';
