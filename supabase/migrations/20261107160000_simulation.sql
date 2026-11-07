-- OUTILS DE SIMULATION.
--
-- POURQUOI CE FICHIER EXISTE. Les règles les plus coûteuses du produit se
-- jouent dans le TEMPS : une série de sept jours, un essai gratuit qui
-- s'écoule, un abonnement qui expire. Les vérifier en attendant une semaine
-- n'est pas une méthode ; toucher l'horloge de la machine non plus, puisque
-- cela déplacerait aussi les dates de consentement, qui sont opposables.
--
-- L'horloge applicative existe depuis la phase 0 (`app_now`, décalage par
-- compte de test). Ce qui manquait : de quoi la PILOTER sans écrire de SQL.
-- Aïda doit pouvoir monter une famille de test, avancer de sept jours, voir ce
-- que l'enfant voit, et tout remettre à zéro.
--
-- CE QUE LA BASE GARANTIT, ET QUI N'EST PAS DANS L'ÉCRAN :
--
--   1. ADMINISTRATEUR SEUL. Chaque fonction commence par `is_staff(['admin'])`,
--      donc exige aussi le second facteur depuis la phase 3d. Un éditeur ne
--      simule rien.
--   2. COMPTES DE TEST SEULEMENT. Aucune de ces fonctions ne touche un compte
--      réel. Le décalage était déjà refusé par un trigger ; la remise à zéro et
--      la vue enfant le refusent ici, avec un message clair plutôt qu'une
--      violation de contrainte.
--   3. LA VUE ENFANT NE REND QUE DES DONNÉES, PAS UNE SESSION. On n'usurpe
--      pas l'identité d'un enfant : la fonction rend un instantané en lecture.
--      Il n'existe donc aucun chemin par lequel un administrateur écrirait
--      « en tant que » quelqu'un.

-- =========================================================== le plafond d'import
-- Un fichier de dix mille lignes n'est pas un import, c'est un incident : la
-- validation et l'écriture tiennent dans UNE transaction, et personne ne veut
-- découvrir la limite de mémoire du serveur en production.
insert into public.app_settings (key, value, description, editor) values
  ('content_import_max_rows', '2000',
   'Nombre maximal de lignes acceptées dans un import. Au-delà, le fichier est refusé avant toute lecture : un import se joue dans une seule transaction.',
   '{"kind":"int","min":1,"max":20000,"group":"import"}')
on conflict (key) do nothing;

-- =========================================================== monter une famille
/**
 * CRÉER UNE FAMILLE DE TEST.
 *
 * Le compte d'authentification est créé EN AMONT, côté serveur, par l'API
 * d'administration : la base ne sait pas fabriquer un mot de passe utilisable
 * par GoTrue. Cette fonction reçoit l'identifiant obtenu et pose tout le reste
 * — drapeau de test, consentement, code parental, enfants — en une fois.
 *
 * Elle écrit le CONSENTEMENT directement, sans passer par `record_consent` :
 * cette dernière écrit pour `auth.uid()`, c'est-à-dire pour l'administrateur
 * qui appelle. Les versions posées sont les versions publiées du moment, comme
 * pour un vrai parent ; une famille de test dont le consentement serait faux
 * ne permettrait pas de tester la porte de consentement.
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
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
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
  'Prépare une famille de test (drapeau, consentement, code, enfants) sur un compte d''authentification existant. Administrateur seul.';

revoke execute on function public.setup_test_family(uuid, text, text, jsonb) from public, anon;
grant execute on function public.setup_test_family(uuid, text, text, jsonb) to authenticated;

-- =========================================================== les lister
/**
 * LES FAMILLES DE TEST, avec leur heure simulée.
 *
 * L'heure simulée est calculée ICI et non à l'écran : c'est `app_now` qui fait
 * foi pour la logique métier, et un écran qui recalculerait « maintenant +
 * décalage » de son côté pourrait afficher autre chose que ce que la base
 * applique. Un outil de simulation qui mentirait d'une heure serait pire que
 * pas d'outil.
 */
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

-- =========================================================== déplacer le temps
/**
 * AVANCER OU RECULER L'HORLOGE D'UN COMPTE DE TEST.
 *
 * Le décalage est ABSOLU, pas relatif : l'écran envoie « +7 jours », pas
 * « ajoute 7 jours à ce qui existe ». Deux clics sur un bouton relatif
 * donneraient quatorze jours sans que personne ne l'ait voulu, et une série de
 * sept jours testée à quatorze n'est plus le même test.
 */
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

-- =========================================================== remettre à zéro
/**
 * REMETTRE UNE FAMILLE DE TEST À ZÉRO.
 *
 * Ce qui part : tout ce qu'un enfant a produit (séries, tentatives, badges,
 * messages d'avatar), les notifications du parent, l'abonnement et le
 * décalage horaire.
 *
 * Ce qui RESTE : le compte, les profils enfants et le consentement. Une
 * remise à zéro n'est pas une suppression — c'est « rejouons le parcours
 * d'apprentissage avec la même famille ». Supprimer les enfants obligerait à
 * les recréer à chaque essai, et changerait leurs identifiants, donc les liens
 * notés par les testeurs.
 *
 * `delete_account` existe pour l'autre geste, et elle est testée par ailleurs.
 */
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

-- =========================================================== voir comme l'enfant
/**
 * CE QUE VOIT CET ENFANT, EN LECTURE.
 *
 * Trois choses à noter.
 *
 * COMPTES DE TEST SEULEMENT. Le `CLAUDE.md` est net : l'assistance ne lit pas
 * le travail d'un enfant. Cette fonction en rend justement le détail — elle ne
 * s'ouvre donc QUE sur une famille de test, montée pour la simulation. Sur un
 * compte réel elle refuse, et c'est la différence entre un outil de test et
 * une fenêtre sur les enfants des autres.
 *
 * AUCUNE SESSION USURPÉE. Un administrateur ne devient pas l'enfant : il reçoit
 * un instantané. La fonction est `stable`, donc elle ne peut rien écrire, même
 * par erreur de code — et la base le garantit, pas l'écran.
 *
 * L'HEURE EST CELLE DU COMPTE. Les dates rendues sortent de `app_now`, sinon un
 * compte avancé de sept jours afficherait une série « d'aujourd'hui » datée de
 * la semaine dernière.
 */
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
