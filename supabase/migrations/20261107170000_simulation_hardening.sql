-- DURCISSEMENT DES OUTILS DE SIMULATION (audit de la phase 4).
--
-- LE DÉFAUT. `setup_test_family` acceptait N'IMPORTE QUEL compte parent
-- existant. Un administrateur — ou une session d'administrateur volée — pouvait
-- donc désigner une FAMILLE RÉELLE : le drapeau `is_test_account` passait à
-- true, le code parental était écrasé, un consentement était inscrit à sa
-- place, et à partir de là tout devenait permis sur ce compte (déplacer son
-- heure, lire le travail de ses enfants, effacer leur progression).
--
-- Le contrôle manquant n'était pas « qui appelle » — cela, c'était déjà
-- vérifié — mais « SUR QUOI ». Un pouvoir légitime exercé sur la mauvaise
-- cible reste une prise de contrôle.
--
-- QUATRE BARRIÈRES, et elles ne se recouvrent pas :
--
--   1. UN DOMAINE RÉSERVÉ. Un compte de test porte une adresse dans un domaine
--      prévu pour ça (réglage `test_account_email_domains`). Une adresse de
--      famille réelle ne peut donc pas être désignée, même par erreur de
--      copier-coller.
--   2. UN COMPTE NEUF ET VIDE. Moins de dix minutes, aucun enfant, aucun
--      consentement, aucun abonnement. Même si quelqu'un créait un compte dans
--      le domaine réservé, il ne pourrait pas s'en servir pour s'emparer d'un
--      compte déjà vivant.
--   3. UN TRIGGER, qui est la VRAIE barrière. Les contrôles des fonctions
--      donnent un message lisible ; le trigger, lui, refuse le passage de
--      `is_test_account` à true par n'importe quel chemin — fonction oubliée,
--      écriture directe, correctif écrit à la hâte un soir de production.
--   4. UN INTERRUPTEUR. Le réglage `simulation_enabled` ferme tous ces outils
--      d'un coup. Il vaut `false` par défaut — c'est-à-dire en production — et
--      le jeu de données local le passe à `true`. Un environnement qui n'a
--      jamais été configuré pour la simulation ne simule rien.
--
-- POURQUOI LA FENÊTRE DE DIX MINUTES N'EST PAS UN RÉGLAGE. Un réglage se
-- change depuis l'administration, donc par celui-là même dont on se méfie :
-- porté à dix ans, il ne protégerait plus rien. Une borne de sécurité ne
-- s'expose pas dans le même écran que ce qu'elle protège.

-- ============================================================= les réglages
insert into public.app_settings (key, value, description, editor) values
  ('test_account_email_domains', '"@test.overlearn.fr,.test"',
   'Suffixes d''adresse autorisés pour un compte de test, séparés par des virgules. Un compte dont l''adresse ne finit par aucun d''eux ne peut PAS devenir un compte de test — c''est ce qui empêche de désigner une famille réelle.',
   '{"kind":"text","group":"simulation"}'),

  -- FAUX par défaut, donc en production. Le jeu de données local le passe à
  -- true (`supabase/seed.sql`) : les outils marchent sur la machine du
  -- développeur et dans la CI, et restent fermés partout ailleurs tant que
  -- personne ne les a ouverts sciemment.
  ('simulation_enabled', 'false',
   'Ouvre les outils de simulation (familles de test, déplacement de l''heure, vue enfant, remise à zéro). À laisser faux en production : ces outils lisent le travail des enfants des comptes de test et déplacent leur horloge.',
   '{"kind":"bool","group":"simulation"}')
on conflict (key) do nothing;

-- ============================================================= les règles
create or replace function public.simulation_is_enabled()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select public.app_setting_bool('simulation_enabled', false)
$fn$;

comment on function public.simulation_is_enabled is
  'Vrai si les outils de simulation sont ouverts sur cet environnement. Faux par défaut, donc en production.';

revoke execute on function public.simulation_is_enabled() from public, anon, authenticated;

/**
 * L'ADRESSE EST-ELLE DANS UN DOMAINE RÉSERVÉ AUX COMPTES DE TEST ?
 *
 * Aucun contrôle de rôle ici, et c'est voulu : cette fonction est la RÈGLE,
 * appelée par le trigger, qui tourne aussi sans session (migrations, jeu de
 * données, clé de service). Un contrôle de rôle la ferait échouer là où elle
 * doit justement s'appliquer. Elle n'est exécutable par aucun client.
 */
create or replace function public.is_reserved_test_email(p_email text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
      from unnest(string_to_array(
             public.app_setting_text('test_account_email_domains', '.test'), ',')) as suffix
     where length(btrim(suffix)) > 0
       and lower(btrim(coalesce(p_email, ''))) like '%' || lower(btrim(suffix))
  )
$fn$;

comment on function public.is_reserved_test_email is
  'Vrai si l''adresse finit par l''un des suffixes réservés aux comptes de test (réglage test_account_email_domains).';

revoke execute on function public.is_reserved_test_email(text) from public, anon, authenticated;

/**
 * La même question, posée par l'ÉCRAN.
 *
 * Deux fonctions pour une comparaison de chaîne, et la raison tient en une
 * phrase : l'une est la règle (sans contrôle de rôle, pour que le trigger
 * puisse l'appeler), l'autre est la porte (avec contrôle de rôle, pour qu'un
 * client ne puisse pas sonder la liste des domaines réservés).
 *
 * L'action d'administration s'en sert AVANT de créer le compte
 * d'authentification : sans cela, une adresse refusée laisserait derrière elle
 * un compte GoTrue inutilisable et une adresse « déjà prise ».
 */
create or replace function public.test_account_email_allowed(p_email text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  return public.is_reserved_test_email(p_email);
end;
$fn$;

revoke execute on function public.test_account_email_allowed(text) from public, anon;
grant execute on function public.test_account_email_allowed(text) to authenticated;

/**
 * CE QUE L'ÉCRAN DOIT SAVOIR : les outils sont-ils ouverts, et quelles
 * adresses sont acceptées.
 *
 * Sans cela, l'écran afficherait un formulaire qui échoue à tous les coups sur
 * un environnement où la simulation est fermée, et les suffixes autorisés
 * seraient recopiés dans le code — donc divergeraient du réglage le jour où
 * quelqu'un le change.
 */
create or replace function public.simulation_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  return jsonb_build_object(
    'enabled', public.simulation_is_enabled(),
    'email_domains', public.app_setting_text('test_account_email_domains', '.test')
  );
end;
$fn$;

revoke execute on function public.simulation_state() from public, anon;
grant execute on function public.simulation_state() to authenticated;

-- ============================================== le trigger, vraie barrière
/**
 * `is_test_account` NE PASSE PAS DE false À true SUR UN COMPTE VIVANT.
 *
 * Ce trigger est la barrière, et les contrôles des fonctions n'en sont que la
 * version lisible. Pourquoi les deux : une fonction peut être réécrite, une
 * autre peut être ajoutée demain par quelqu'un qui n'aura pas lu ce fichier,
 * et un correctif urgent peut écrire directement dans la table. Le trigger
 * couvre tous ces chemins, y compris celui qu'on n'a pas prévu.
 *
 * Il ne dépend PAS de `auth.uid()`, contrairement à la garde du consentement :
 * ici, le chemin sans session (clé de service, migration, script) est
 * précisément l'un de ceux qu'il faut couvrir.
 *
 * Le chemin INVERSE reste libre : un compte de test peut redevenir un compte
 * ordinaire. C'est la direction qui retire des pouvoirs, pas celle qui en
 * donne.
 */
create or replace function public.parents_test_account_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_email text;
  v_created timestamptz;
begin
  if not new.is_test_account then
    return new;
  end if;

  if tg_op = 'UPDATE' and coalesce(old.is_test_account, false) then
    return new;
  end if;

  select u.email, u.created_at into v_email, v_created
    from auth.users as u where u.id = new.id;

  if not public.is_reserved_test_email(v_email) then
    raise exception
      'Un compte de test doit porter une adresse dans un domaine réservé (%). Adresse refusée : %.',
      public.app_setting_text('test_account_email_domains', '.test'), coalesce(v_email, 'aucune')
      using errcode = 'OL055';
  end if;

  -- DIX MINUTES, sur l'horloge réelle. Un compte qu'on vient de créer pour
  -- jouer un scénario a quelques secondes ; un compte de famille en a des
  -- jours. La borne n'est pas un réglage : voir l'en-tête du fichier.
  if v_created is null or v_created < now() - interval '10 minutes' then
    raise exception
      'Un compte ne devient un compte de test que dans les dix minutes qui suivent sa création.'
      using errcode = 'OL056';
  end if;

  if exists (select 1 from public.children where parent_id = new.id)
     or exists (select 1 from public.consents where parent_id = new.id)
     or exists (select 1 from public.subscriptions where parent_id = new.id) then
    raise exception
      'Un compte qui a déjà des enfants, un consentement ou un abonnement ne devient pas un compte de test.'
      using errcode = 'OL056';
  end if;

  return new;
end;
$fn$;

comment on function public.parents_test_account_guard is
  'Refuse le passage de is_test_account à true sur un compte hors domaine réservé, ancien, ou déjà vivant (OL055, OL056).';

create trigger parents_test_account_guard
  before insert or update on public.parents
  for each row execute function public.parents_test_account_guard();

revoke execute on function public.parents_test_account_guard() from public, anon, authenticated;

-- ===================================================== setup_test_family
/**
 * CRÉER UNE FAMILLE DE TEST — version durcie.
 *
 * Même corps qu'en phase 4, trois contrôles de plus : l'interrupteur, le
 * domaine réservé, et le compte neuf et vide. Les messages sont explicites
 * parce qu'ils s'affichent à Aïda ; le refus, lui, serait de toute façon
 * prononcé par le trigger.
 */
create or replace function public.setup_test_family(
  p_user_id uuid,
  p_display_name text,
  p_pin text,
  p_children jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_child jsonb;
  v_terms text;
  v_privacy text;
  v_count integer := 0;
  v_email text;
  v_created timestamptz;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  if p_pin !~ '^[0-9]{4,6}$' then
    raise exception 'Le code parental doit comporter de 4 à 6 chiffres.'
      using errcode = 'check_violation';
  end if;

  if jsonb_typeof(p_children) <> 'array' or jsonb_array_length(p_children) = 0 then
    raise exception 'Au moins un enfant est attendu.' using errcode = 'OL052';
  end if;

  if not exists (select 1 from public.parents where id = p_user_id) then
    raise exception 'Aucun compte à préparer : le compte d''authentification doit exister d''abord.'
      using errcode = 'OL052';
  end if;

  select u.email, u.created_at into v_email, v_created
    from auth.users as u where u.id = p_user_id;

  -- LE CONTRÔLE QUI MANQUAIT. Sans lui, cette fonction acceptait une famille
  -- réelle : écrasement du code parental, faux consentement, puis tout le
  -- reste.
  if not public.is_reserved_test_email(v_email) then
    raise exception
      'Un compte de test doit porter une adresse dans un domaine réservé (%). Adresse refusée : %.',
      public.app_setting_text('test_account_email_domains', '.test'), coalesce(v_email, 'aucune')
      using errcode = 'OL055';
  end if;

  if v_created is null or v_created < now() - interval '10 minutes' then
    raise exception
      'Un compte ne devient un compte de test que dans les dix minutes qui suivent sa création.'
      using errcode = 'OL056';
  end if;

  if exists (select 1 from public.children where parent_id = p_user_id)
     or exists (select 1 from public.consents where parent_id = p_user_id)
     or exists (select 1 from public.subscriptions where parent_id = p_user_id) then
    raise exception
      'Un compte qui a déjà des enfants, un consentement ou un abonnement ne devient pas un compte de test.'
      using errcode = 'OL056';
  end if;

  v_terms := public.current_legal_version('terms');
  v_privacy := public.current_legal_version('privacy');

  if v_terms is null or v_privacy is null then
    raise exception 'Aucun texte juridique publié : le consentement ne peut pas être recueilli.'
      using errcode = 'OL005';
  end if;

  update public.parents
     set is_test_account = true,
         display_name = btrim(p_display_name),
         pin_hash = extensions.crypt(p_pin, extensions.gen_salt('bf'))
   where id = p_user_id;

  insert into public.consents (parent_id, consented_at, terms_version, privacy_version)
  values (p_user_id, now(), v_terms, v_privacy);

  for v_child in select value from jsonb_array_elements(p_children) loop
    insert into public.children (parent_id, first_name, level_code)
    values (
      p_user_id,
      btrim(v_child ->> 'first_name'),
      btrim(v_child ->> 'level_code')
    );
    v_count := v_count + 1;
  end loop;

  perform public.record_audit(
    'test_family_created', 'parent', p_user_id::text,
    jsonb_build_object('children', v_count)
  );

  return jsonb_build_object('parent_id', p_user_id, 'children', v_count);
end;
$fn$;

comment on function public.setup_test_family is
  'Prépare une famille de test sur un compte NEUF, VIDE et dans un domaine réservé. Administrateur seul, et seulement si la simulation est ouverte.';

revoke execute on function public.setup_test_family(uuid, text, text, jsonb) from public, anon;
grant execute on function public.setup_test_family(uuid, text, text, jsonb) to authenticated;

-- ============================ les autres fonctions, derrière l'interrupteur
-- Reprises à l'identique de la phase 4, avec le contrôle de `simulation_enabled`
-- ajouté juste après celui du rôle. Une migration ne se modifie pas après coup :
-- elles sont redéfinies, pas corrigées sur place.

create or replace function public.test_families()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'display_name'), '[]'::jsonb)
    into v_result
    from (
      select jsonb_build_object(
               'parent_id', p.id,
               'display_name', p.display_name,
               'created_at', p.created_at,
               'offset_seconds', coalesce(o.offset_seconds, 0),
               'simulated_now', public.app_now(p.id),
               'real_now', now(),
               'consent_is_current', public.consent_is_current(p.id),
               'subscription_status', coalesce(
                 (select s.status::text from public.subscriptions as s where s.parent_id = p.id),
                 'none'
               ),
               'children', coalesce(
                 (
                   select jsonb_agg(
                            jsonb_build_object(
                              'child_id', c.id,
                              'first_name', c.first_name,
                              'level_code', c.level_code
                            )
                            order by c.created_at
                          )
                     from public.children as c
                    where c.parent_id = p.id
                 ),
                 '[]'::jsonb
               )
             ) as entry
        from public.parents as p
        left join public.app_time_offsets as o on o.parent_id = p.id
       where p.is_test_account
    ) as rows;

  return v_result;
end;
$fn$;

comment on function public.test_families is
  'Familles de test avec leur décalage et l''heure simulée que la base applique. Administrateur seul.';

revoke execute on function public.test_families() from public, anon;
grant execute on function public.test_families() to authenticated;

create or replace function public.set_test_time_offset(
  p_parent_id uuid,
  p_offset_seconds integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_is_test boolean;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  select is_test_account into v_is_test from public.parents where id = p_parent_id;

  if v_is_test is null then
    raise exception 'Compte inconnu.' using errcode = 'OL034';
  end if;

  -- Le trigger de la phase 0 refuserait déjà un compte réel, mais avec une
  -- violation de contrainte. Un refus lisible vaut mieux à l'écran.
  if not v_is_test then
    raise exception 'Ce compte n''est pas un compte de test : son heure ne se déplace pas.'
      using errcode = 'OL053';
  end if;

  insert into public.app_time_offsets (parent_id, offset_seconds)
  values (p_parent_id, p_offset_seconds)
  on conflict (parent_id) do update set offset_seconds = excluded.offset_seconds;

  perform public.record_audit(
    'test_time_offset_set', 'parent', p_parent_id::text,
    jsonb_build_object('offset_seconds', p_offset_seconds)
  );

  return jsonb_build_object(
    'parent_id', p_parent_id,
    'offset_seconds', p_offset_seconds,
    'simulated_now', public.app_now(p_parent_id)
  );
end;
$fn$;

comment on function public.set_test_time_offset is
  'Pose le décalage horaire ABSOLU d''un compte de test et rend l''heure simulée. Administrateur seul.';

revoke execute on function public.set_test_time_offset(uuid, integer) from public, anon;
grant execute on function public.set_test_time_offset(uuid, integer) to authenticated;

create or replace function public.reset_test_family(p_parent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_is_test boolean;
  v_sessions integer;
  v_badges integer;
  v_messages integer;
  v_notifications integer;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  select is_test_account into v_is_test from public.parents where id = p_parent_id;

  if v_is_test is null then
    raise exception 'Compte inconnu.' using errcode = 'OL034';
  end if;

  if not v_is_test then
    raise exception 'Ce compte n''est pas un compte de test : il ne se remet pas à zéro.'
      using errcode = 'OL053';
  end if;

  -- Les séries d'abord : les tentatives partent en cascade, et le compte rendu
  -- resterait juste même si l'ordre changeait.
  delete from public.attempt_sessions
   where child_id in (select id from public.children where parent_id = p_parent_id);
  get diagnostics v_sessions = row_count;

  delete from public.student_badges
   where child_id in (select id from public.children where parent_id = p_parent_id);
  get diagnostics v_badges = row_count;

  delete from public.avatar_messages
   where child_id in (select id from public.children where parent_id = p_parent_id);
  get diagnostics v_messages = row_count;

  delete from public.notifications where parent_id = p_parent_id;
  get diagnostics v_notifications = row_count;

  delete from public.subscriptions where parent_id = p_parent_id;

  update public.children set avatar = '{}'::jsonb where parent_id = p_parent_id;

  update public.app_time_offsets set offset_seconds = 0 where parent_id = p_parent_id;

  perform public.record_audit('test_family_reset', 'parent', p_parent_id::text, null);

  return jsonb_build_object(
    'sessions', v_sessions,
    'badges', v_badges,
    'avatar_messages', v_messages,
    'notifications', v_notifications
  );
end;
$fn$;

comment on function public.reset_test_family is
  'Efface le travail, les badges, les messages, l''abonnement et le décalage d''une famille de test. Garde le compte et les enfants. Administrateur seul.';

revoke execute on function public.reset_test_family(uuid) from public, anon;
grant execute on function public.reset_test_family(uuid) to authenticated;

create or replace function public.test_child_view(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_is_test boolean;
  v_result jsonb;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  if not public.simulation_is_enabled() then
    raise exception 'Les outils de simulation sont désactivés sur cet environnement.'
      using errcode = 'OL054';
  end if;

  select c.parent_id, p.is_test_account
    into v_parent_id, v_is_test
    from public.children as c
    join public.parents as p on p.id = c.parent_id
   where c.id = p_child_id;

  if v_parent_id is null then
    raise exception 'Profil inconnu.' using errcode = 'OL034';
  end if;

  if not v_is_test then
    raise exception 'Cet enfant n''appartient pas à une famille de test : son travail ne s''affiche pas ici.'
      using errcode = 'OL053';
  end if;

  select jsonb_build_object(
      'child_id', c.id,
      'parent_id', c.parent_id,
      'first_name', c.first_name,
      'level_code', c.level_code,
      'avatar', c.avatar,
      'simulated_now', public.app_now(c.parent_id),
      'answered', (
        select count(*) from public.attempts as a where a.child_id = c.id
      ),
      'correct', (
        select count(*) from public.attempts as a where a.child_id = c.id and a.is_correct
      ),
      'distinct_days', (
        select count(distinct (a.answered_at at time zone 'UTC')::date)
          from public.attempts as a
         where a.child_id = c.id and a.answered_at is not null
      ),
      'badges', coalesce(
        (
          select jsonb_agg(
                   jsonb_build_object('code', b.badge_code, 'awarded_at', b.awarded_at)
                   order by b.awarded_at
                 )
            from public.student_badges as b
           where b.child_id = c.id
        ),
        '[]'::jsonb
      )
    )
    into v_result
    from public.children as c
   where c.id = p_child_id;

  return v_result;
end;
$fn$;

comment on function public.test_child_view is
  'Instantané en LECTURE de ce qu''a fait un enfant d''une famille de test. Refuse un compte réel. Administrateur seul.';

revoke execute on function public.test_child_view(uuid) from public, anon;
grant execute on function public.test_child_view(uuid) to authenticated;
