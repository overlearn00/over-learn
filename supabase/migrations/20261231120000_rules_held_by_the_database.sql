-- LES RÈGLES QUI PROTÈGENT LES FAMILLES SONT TENUES PAR LA BASE (ADR 0096).
--
-- Le site, l'iPhone et Android parlent à la même base, et l'API REST aussi : une
-- règle qu'un seul écran applique n'est pas une règle. Aucune ligne existante n'est
-- modifiée ni supprimée par cette migration.

-- ================================= 1. supprimer un contenu passe par delete_content
-- `delete_content` vérifie qu'aucun enfant n'a travaillé dessus et l'écrit au journal.
-- C'est désormais le seul chemin. Les images (`media`) gardent leur règle : lot W2.
revoke delete on
  public.exercises, public.badges, public.texts, public.lessons, public.themes,
  public.subjects, public.school_levels, public.languages, public.ui_strings,
  public.avatar_items
from authenticated;

-- Second verrou : une politique `for all` rouvrirait la suppression le jour où le
-- privilège reviendrait. Chaque geste a la sienne, comme pour `media`. La lecture en
-- fait partie : c'est elle qui montre les brouillons à l'équipe.
do $do$
declare
  v_table text;
  v_staff constant text :=
    'public.is_staff(array[''admin'', ''editor'']::public.staff_role[])';
begin
  foreach v_table in array array[
    'exercises', 'badges', 'texts', 'lessons', 'themes',
    'subjects', 'school_levels', 'languages', 'ui_strings', 'avatar_items'
  ]
  loop
    execute format('drop policy if exists %I on public.%I', v_table || '_write_staff', v_table);
    execute format('drop policy if exists %I on public.%I', v_table || '_read_staff', v_table);
    execute format('drop policy if exists %I on public.%I', v_table || '_insert_staff', v_table);
    execute format('drop policy if exists %I on public.%I', v_table || '_update_staff', v_table);
    execute format('create policy %I on public.%I for select to authenticated using (%s)',
      v_table || '_read_staff', v_table, v_staff);
    execute format('create policy %I on public.%I for insert to authenticated with check (%s)',
      v_table || '_insert_staff', v_table, v_staff);
    execute format('create policy %I on public.%I for update to authenticated using (%s) with check (%s)',
      v_table || '_update_staff', v_table, v_staff, v_staff);
  end loop;
end;
$do$;

-- LA CLÉ D'UNE LIGNE NE CHANGE JAMAIS (OL074). Plusieurs clés étrangères suivent un
-- renommage en cascade, et des réponses, des avancements de lecture ou des écrans
-- désignent une ligne par sa clé sans que la base le sache. Un déclencheur, et non un
-- retrait de droit : les applications enregistrent en renvoyant la clé inchangée, ce
-- qui demande le droit de l'écrire. Seul un changement réel est refusé, à tous.
create or replace function public.freeze_row_key()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_column text;
begin
  foreach v_column in array tg_argv loop
    if to_jsonb(new) -> v_column is distinct from to_jsonb(old) -> v_column then
      raise exception 'La clé « % » de % ne change plus après la création.', v_column, tg_table_name
        using errcode = 'OL074';
    end if;
  end loop;
  return new;
end;
$fn$;
comment on function public.freeze_row_key is
  'Refuse (OL074) de changer les colonnes données en argument : la clé d''une ligne est fixée à sa création.';
revoke execute on function public.freeze_row_key() from public, anon, authenticated;

do $do$
declare
  v_table text;
  v_keys text;
begin
  for v_table, v_keys in
    select * from (values
      ('exercises', '''id'''), ('texts', '''id'''), ('lessons', '''id'''),
      ('badges', '''code'''), ('themes', '''slug'''), ('subjects', '''code'''),
      ('school_levels', '''code'''), ('languages', '''code'''), ('avatar_items', '''key'''),
      ('ui_strings', '''key'', ''lang'''),
      ('faq_items', '''id'''), ('plans', '''id'''), ('media', '''id'''), ('legal_documents', '''id''')
    ) as frozen(table_name, key_columns)
  loop
    execute format('drop trigger if exists %I on public.%I', v_table || '_key_frozen', v_table);
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.freeze_row_key(%s)',
      v_table || '_key_frozen', v_table, v_keys);
  end loop;
end;
$do$;

-- LE MOT QUI CONFIRME LA SUPPRESSION D'UN COMPTE (OL075). `delete_account` refuse un mot
-- attendu trop court : mal choisi, il fermerait la suppression à tous les parents. Il
-- reste donc un mot qu'on peut recopier. La valeur vide garde son refus d'origine.
create or replace function public.ui_strings_confirmation_word()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_word text := btrim(new.value);
begin
  if v_word <> '' and (
    length(v_word) not between 3 and 40 or v_word !~ '^[[:alnum:]]+( [[:alnum:]]+)*$'
  ) then
    raise exception 'Le mot de confirmation doit compter de 3 à 40 lettres ou chiffres.'
      using errcode = 'OL075';
  end if;
  return new;
end;
$fn$;
comment on function public.ui_strings_confirmation_word is
  'Refuse (OL075) un mot de confirmation que les parents ne pourraient pas recopier pour supprimer leur compte.';
revoke execute on function public.ui_strings_confirmation_word() from public, anon, authenticated;

drop trigger if exists ui_strings_confirmation_word on public.ui_strings;
create trigger ui_strings_confirmation_word
  before insert or update of value on public.ui_strings
  for each row when (new.key = 'settings.delete.keyword')
  execute function public.ui_strings_confirmation_word();

-- Trois tables d'administration au même droit. Aucun client n'y écrit directement :
-- un rôle passe par `grant_staff_role` et `revoke_staff_role`, une heure simulée par
-- `set_test_time_offset`. Un réglage se modifie, il ne se crée ni ne se supprime.
revoke insert, update, delete on public.staff_members from authenticated;
revoke insert, update, delete on public.app_time_offsets from authenticated;
revoke insert, delete on public.app_settings from authenticated;

drop policy if exists staff_admin_all on public.staff_members;
drop policy if exists staff_admin_read on public.staff_members;
create policy staff_admin_read on public.staff_members
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

drop policy if exists app_time_offsets_admin_all on public.app_time_offsets;
drop policy if exists app_time_offsets_admin_read on public.app_time_offsets;
create policy app_time_offsets_admin_read on public.app_time_offsets
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

drop policy if exists app_settings_write_admin on public.app_settings;
drop policy if exists app_settings_update_admin on public.app_settings;
create policy app_settings_update_admin on public.app_settings
  for update to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

-- ============================== 2. le journal des suppressions de compte se lit, c'est tout
-- La table est née avant le retrait des droits par défaut (`20261106120000`).
revoke all on public.account_deletion_events from anon, authenticated;
grant select on public.account_deletion_events to authenticated;

-- Redit ici parce que tout le reste en dépend : une table future naît fermée.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;

-- =================================================== 3. un consentement passe par record_consent
-- Elle fixe la date elle-même et n'accepte que les versions en vigueur.
revoke insert on public.consents from authenticated;
drop policy if exists consents_insert_self on public.consents;

-- ================================================ 4. un texte légal en vigueur ne bouge plus
-- L'ADR 0027 fige un texte PUBLIÉ parce que des consentements le désignent. Personne
-- n'a pu accepter une version dont la date n'est pas arrivée : elle reste donc un
-- brouillon, qui se corrige, se reporte, s'annule ou se supprime.
create or replace function public.legal_documents_immutable_once_published()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if old.published_at is null or old.published_at > now() then
    if tg_op = 'DELETE' then
      return old;
    end if;
    return new;
  end if;

  if tg_op = 'DELETE' then
    raise exception 'Un texte légal en vigueur ne se supprime pas : des consentements le désignent.'
      using errcode = 'OL037';
  end if;

  -- La ligne ENTIÈRE : la date de publication en fait partie, et une colonne ajoutée
  -- plus tard aussi.
  if to_jsonb(new) - 'updated_at' is distinct from to_jsonb(old) - 'updated_at' then
    raise exception 'Un texte légal en vigueur ne change plus : créer une nouvelle version.'
      using errcode = 'OL037';
  end if;

  return new;
end;
$fn$;

comment on function public.legal_documents_immutable_once_published is
  'Refuse (OL037) toute modification et toute suppression d''un texte légal entré en vigueur, quel que soit le chemin (ADR 0027, ADR 0096).';

revoke execute on function public.legal_documents_immutable_once_published()
  from public, anon, authenticated;

drop trigger if exists legal_documents_immutable_once_published on public.legal_documents;
create trigger legal_documents_immutable_once_published
  before update or delete on public.legal_documents
  for each row execute function public.legal_documents_immutable_once_published();

-- Une version naît brouillon, et une date de publication ne s'écrit pas au passé :
-- elle dirait en vigueur un texte que personne n'a pu lire ce jour-là.
drop policy if exists legal_documents_write_admin on public.legal_documents;
drop policy if exists legal_documents_read_admin on public.legal_documents;
drop policy if exists legal_documents_insert_admin on public.legal_documents;
drop policy if exists legal_documents_update_admin on public.legal_documents;
drop policy if exists legal_documents_delete_admin on public.legal_documents;

create policy legal_documents_read_admin on public.legal_documents
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));
create policy legal_documents_insert_admin on public.legal_documents
  for insert to authenticated
  with check (public.is_staff(array['admin']::public.staff_role[]) and published_at is null);
create policy legal_documents_update_admin on public.legal_documents
  for update to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (
    public.is_staff(array['admin']::public.staff_role[])
    and (published_at is null or published_at >= now())
  );
create policy legal_documents_delete_admin on public.legal_documents
  for delete to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

-- ======================================== 5. ce qu'un parent écrit directement, et rien d'autre
-- Un profil se crée avec trois colonnes, celles des trois clients. L'avatar passe par
-- `set_child_avatar`, qui vérifie chaque pièce ; le confort de lecture par
-- `set_reading_preferences`.
revoke insert on public.children from authenticated;
grant insert (parent_id, first_name, level_code) on public.children to authenticated;
revoke update (avatar) on public.children from authenticated;

-- LES LONGUEURS. Un déclencheur et non une contrainte : une contrainte se vérifie à
-- chaque écriture de la ligne, et un ancien nom trop long bloquerait un simple
-- changement de langue. Seule une valeur NOUVELLE est mesurée.
create or replace function public.parents_bound_free_values()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if (tg_op = 'INSERT' or new.display_name is distinct from old.display_name)
     and length(new.display_name) > 100 then
    raise exception 'Nom affiché trop long (100 caractères au plus).' using errcode = 'OL073';
  end if;

  -- Deux interrupteurs, et rien qui n'en soit pas un.
  if (tg_op = 'INSERT' or new.notification_prefs is distinct from old.notification_prefs)
     and jsonb_typeof(new.notification_prefs) = 'object'
     and exists (
       select 1 from jsonb_each(new.notification_prefs) as pref
        where pref.key not in ('in_app', 'email') or jsonb_typeof(pref.value) <> 'boolean'
     ) then
    raise exception 'Préférence de notification inconnue.' using errcode = 'check_violation';
  end if;

  return new;
end;
$fn$;

comment on function public.parents_bound_free_values is
  'Borne ce qu''un parent écrit dans son compte : 100 caractères de nom affiché (OL073), deux interrupteurs de notification.';

-- La contrainte existante mesure le prénom sans ses espaces : elle ne borne pas ce qui
-- est rangé.
create or replace function public.children_bound_first_name()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if (tg_op = 'INSERT' or new.first_name is distinct from old.first_name)
     and length(new.first_name) > 60 then
    raise exception 'Prénom trop long (60 caractères au plus).' using errcode = 'OL073';
  end if;
  return new;
end;
$fn$;

comment on function public.children_bound_first_name is
  'Refuse (OL073) un prénom de plus de 60 caractères, espaces compris.';

revoke execute on function public.parents_bound_free_values() from public, anon, authenticated;
revoke execute on function public.children_bound_first_name() from public, anon, authenticated;

drop trigger if exists parents_bound_free_values on public.parents;
create trigger parents_bound_free_values
  before insert or update of display_name, notification_prefs on public.parents
  for each row execute function public.parents_bound_free_values();

drop trigger if exists children_bound_first_name on public.children;
create trigger children_bound_first_name
  before insert or update of first_name on public.children
  for each row execute function public.children_bound_first_name();

-- =========================================== 6. le contenu publié se lit avec un compte
-- Décision d'Ibrahima. Restent lisibles sans compte : textes d'interface, langues,
-- textes légaux, matières, niveaux ouverts, formules, questions fréquentes et réglages
-- du site — ce que lisent l'accueil, la démonstration, l'inscription et les écrans des
-- applications avant la connexion.
revoke all on public.exercises, public.texts, public.lessons, public.badges, public.themes,
  public.avatar_items, public.media from anon;

alter policy exercises_read_published on public.exercises to authenticated;
alter policy texts_read_published on public.texts to authenticated;
alter policy badges_read_published on public.badges to authenticated;
alter policy themes_read_published on public.themes to authenticated;
alter policy media_read_published on public.media to authenticated;
alter policy media_objects_read_published on storage.objects to authenticated;

-- UNE image reste publique : celle que l'administration a choisie pour l'accueil. Le
-- visiteur n'en lit que ce qui sert à l'afficher.
grant select (id, path, mime_type, byte_size, width, height, alt, status)
  on public.media to anon;

drop policy if exists media_read_home on public.media;
create policy media_read_home on public.media
  for select to anon
  using (
    status = 'published'
    and id::text = (
      select s.value #>> '{}' from public.app_settings as s where s.key = 'site_hero_media_id'
    )
  );

-- La fiche se cherche avec les droits du visiteur : il ne voit que celle de l'accueil.
drop policy if exists media_objects_read_home on storage.objects;
create policy media_objects_read_home on storage.objects
  for select to anon
  using (
    bucket_id = 'media'
    and exists (select 1 from public.media as m where m.path = storage.objects.name)
  );

-- ================================================== 7. cinq essais de code, même simultanés
-- `delete_child` et `delete_account` passent par `verify_parent_pin` : le verrou vaut
-- pour elles, jusqu'à la fin de leur transaction. Seule la lecture du code change.
create or replace function public.verify_parent_pin(p_pin text)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_hash text;
  v_now timestamptz;
  v_failed integer := 0;
  v_locked_until timestamptz;
  -- Cinq essais, quinze minutes : les mêmes valeurs qu'avant, au même
  -- endroit. Les déplacer dans `app_settings` est une autre décision, qui se
  -- prend avec Ibrahima.
  v_max_failed constant integer := 5;
  v_lock_for constant interval := interval '15 minutes';
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  -- UN ESSAI À LA FOIS PAR COMPTE. La ligne du parent est verrouillée AVANT de lire le
  -- compteur : le suivant attend, puis lit le compteur à jour. `no key update` suffit
  -- et laisse passer les écritures qui ne font que désigner ce parent.
  select pin_hash into v_hash from public.parents where id = v_uid for no key update;

  -- Aucun code défini : l'espace parent n'est pas verrouillé.
  if v_hash is null then
    return 'ok';
  end if;

  v_now := public.app_now(v_uid);

  select failed_count, locked_until into v_failed, v_locked_until
    from public.parent_pin_attempts where parent_id = v_uid;

  -- Verrou déjà actif : rien à écrire, donc l'exception ne coûte rien.
  if v_locked_until is not null and v_locked_until > v_now then
    raise exception 'Trop d''essais. Réessayer plus tard.' using errcode = 'OL001';
  end if;

  -- Verrou expiré : on repart de zéro.
  if v_locked_until is not null then
    v_failed := 0;
  end if;

  if v_hash = extensions.crypt(p_pin, v_hash) then
    delete from public.parent_pin_attempts where parent_id = v_uid;
    return 'ok';
  end if;

  v_failed := coalesce(v_failed, 0) + 1;

  insert into public.parent_pin_attempts (parent_id, failed_count, last_failed_at, locked_until)
  values (
    v_uid,
    v_failed,
    v_now,
    case when v_failed >= v_max_failed then v_now + v_lock_for else null end
  )
  on conflict (parent_id) do update
    set failed_count = excluded.failed_count,
        last_failed_at = excluded.last_failed_at,
        locked_until = excluded.locked_until;

  -- Le RETURN laisse la transaction se valider : le compteur et le verrou
  -- qu'on vient d'écrire sont bien là quand l'écran affiche le message.
  if v_failed >= v_max_failed then
    return 'locked';
  end if;

  return 'wrong';
end;
$fn$;

create or replace function public.set_parent_pin(p_new_pin text, p_current_pin text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_hash text;
  v_status text;
begin
  if v_uid is null then
    raise exception 'Connexion requise.' using errcode = 'insufficient_privilege';
  end if;

  if p_new_pin !~ '^[0-9]{4,6}$' then
    raise exception 'Le code parental doit comporter de 4 à 6 chiffres.'
      using errcode = 'check_violation';
  end if;

  -- Même verrou que `verify_parent_pin`, dès la première lecture : « aucun code défini »
  -- doit rester vrai jusqu'à l'écriture.
  select pin_hash into v_hash from public.parents where id = v_uid for no key update;

  if v_hash is not null then
    -- verify_parent_pin lève OL001 si le compte était déjà verrouillé : rien à
    -- conserver dans ce cas. Sinon elle enregistre l'échec, et le RETURN
    -- ci-dessous laisse la transaction se valider.
    v_status := public.verify_parent_pin(coalesce(p_current_pin, ''));
    if v_status = 'locked' then
      return 'locked';
    end if;
    if v_status <> 'ok' then
      return 'wrong_current_pin';
    end if;
  end if;

  update public.parents
     set pin_hash = extensions.crypt(p_new_pin, extensions.gen_salt('bf'))
   where id = v_uid;

  delete from public.parent_pin_attempts where parent_id = v_uid;

  return 'ok';
end;
$fn$;

-- ================================== 8. une réponse porte sur une question qui existe
-- Deux contrôles ajoutés après « l'exercice n'a jamais existé » ; le reste est repris
-- de `20261129110000`.
create or replace function public.record_attempt(
  p_session_id uuid,
  p_exercise_id uuid,
  p_choice_id text default null,
  p_item_index integer default 0,
  p_hints_used integer default 0,
  p_client_elapsed_ms integer default null,
  p_outcome public.attempt_outcome default 'answered',
  p_skip_if_unpublished boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_child_id uuid;
  v_parent_id uuid;
  v_ended_at timestamptz;
  v_max_tries integer;
  v_answered integer;
  v_highest integer;
  v_attempt_no integer;
  v_correct_choice text;
  v_exercise_published boolean;
  v_is_correct boolean;
  v_now timestamptz;
  v_started_at timestamptz;
  v_choice_id text := nullif(btrim(coalesce(p_choice_id, '')), '');
  -- Ce qui sera réellement écrit. Il ne vaut pas toujours `p_outcome` : une
  -- réponse sur un exercice dépublié devient un saut quand l'appelant l'a
  -- demandé.
  v_outcome public.attempt_outcome := p_outcome;
  -- `true` seulement quand la fonction a changé le geste d'elle-même. Le
  -- retour le dit, pour qu'un client sache distinguer « l'enfant a passé la
  -- question » de « la question a disparu sous ses yeux » et choisisse son
  -- message.
  v_auto_skipped boolean := false;
begin
  select s.child_id, c.parent_id, s.ended_at
    into v_child_id, v_parent_id, v_ended_at
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour continuer les exercices.'
      using errcode = 'OL020';
  end if;

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

  select e.correct_choice_id,
         (e.status = 'published' and (e.publish_at is null or e.publish_at <= now()))
    into v_correct_choice, v_exercise_published
    from public.exercises as e
   where e.id = p_exercise_id;

  -- L'exercice n'a JAMAIS existé : aucun geste n'a de sens dessus, et le
  -- drapeau n'ouvre pas la porte à un identifiant inventé.
  if v_correct_choice is null then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  -- UN EXERCICE PORTE UNE QUESTION, donc un seul numéro : zéro, celui que les trois
  -- clients envoient. Tout autre désigne une question qui n'existe pas.
  if p_item_index is distinct from 0 then
    raise exception 'Cet exercice ne porte pas de question %.', p_item_index
      using errcode = 'OL012';
  end if;

  if length(v_choice_id) > 100 then
    raise exception 'Réponse trop longue.' using errcode = 'OL073';
  end if;

  -- IL EXISTE MAIS N'EST PLUS PUBLIÉ. On refuse toujours de le NOTER — on ne
  -- note personne sur une question retirée. Mais si l'appelant a dit qu'il
  -- était au milieu d'une série, on SAUTE ici, dans la même transaction, au
  -- lieu de lui renvoyer OL012 pour qu'il rappelle la fonction.
  if p_outcome = 'answered' and not v_exercise_published then
    if p_skip_if_unpublished then
      v_outcome := 'skipped';
      v_auto_skipped := true;
      -- Un saut ne porte aucune réponse : le choix coché ne veut plus rien
      -- dire sur une question qui ne sera pas notée.
      v_choice_id := null;
    else
      raise exception 'Exercice introuvable ou non publié.'
        using errcode = 'OL012';
    end if;
  end if;

  v_now := public.app_now(v_parent_id);
  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  select count(*) filter (where a.outcome = 'answered')::integer,
         coalesce(max(a.attempt_no), 0)::integer
    into v_answered, v_highest
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  -- Le plafond ne compte QUE les réponses, et il ne s'applique donc pas à un
  -- saut : sauter une question déjà essayée deux fois doit rester possible,
  -- sinon on retombe dans l'impasse qu'on corrige.
  if v_outcome = 'answered' and v_answered + 1 > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  -- Deux plages de numéros qui ne se touchent pas (audit de la PR 26, point 4) :
  -- une réponse prend son rang parmi les réponses, un saut prend un numéro
  -- au-dessus du plafond et au-dessus de tout ce qui existe.
  v_attempt_no := case
                    when v_outcome = 'answered' then v_answered + 1
                    else greatest(v_highest, v_max_tries) + 1
                  end;

  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (v_outcome = 'answered' and v_choice_id is not null and v_choice_id = v_correct_choice);

  insert into public.attempts (
    session_id, child_id, exercise_id, item_index, attempt_no,
    answer, is_correct, hints_used, started_at, answered_at,
    client_elapsed_ms, outcome
  ) values (
    p_session_id, v_child_id, p_exercise_id, p_item_index, v_attempt_no,
    case when v_choice_id is null then null else jsonb_build_object('choice_id', v_choice_id) end,
    v_is_correct,
    greatest(coalesce(p_hints_used, 0), 0),
    v_started_at,
    case when v_outcome = 'answered' then v_now else null end,
    p_client_elapsed_ms,
    v_outcome
  );

  return jsonb_build_object(
    'is_correct', v_is_correct,
    'attempt_no', v_attempt_no,
    -- Ce qui reste se compte en RÉPONSES, pas en lignes.
    'tries_left', case
                    when v_outcome = 'answered' then greatest(v_max_tries - (v_answered + 1), 0)
                    else 0
                  end,
    'hints_used', greatest(coalesce(p_hints_used, 0), 0),
    -- C'est CETTE clé que l'écran lit, et non l'absence d'erreur : elle dit
    -- `skipped` quand la question a été écartée, quelle qu'en soit la raison.
    'outcome', v_outcome,
    -- Et celle-ci dit POURQUOI, quand la base a tranché seule.
    'auto_skipped', v_auto_skipped
  );
end;
$fn$;

create or replace function public.end_attempt_session(p_session_id uuid, p_result jsonb default '{}'::jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
begin
  select c.parent_id
    into v_parent_id
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  if jsonb_typeof(coalesce(p_result, '{}'::jsonb)) <> 'object' then
    raise exception 'Le résultat d''une série doit être un objet.'
      using errcode = 'OL014';
  end if;

  -- Les trois clients envoient un objet vide.
  if length(p_result::text) > 2000 then
    raise exception 'Résultat de série trop long.' using errcode = 'OL073';
  end if;

  update public.attempt_sessions
     set ended_at = public.app_now(v_parent_id),
         result = coalesce(p_result, '{}'::jsonb)
   where id = p_session_id
     and ended_at is null;
end;
$fn$;

-- ==================================================================== les textes
insert into public.ui_strings (key, lang, value, context) values
  ('error.OL073', 'fr', 'Ce texte est trop long. Raccourcissez-le.',
   'Refus d''une saisie qui dépasse la longueur permise'),
  ('error.OL073', 'en', 'This text is too long. Please shorten it.',
   'Refusal of an entry over the allowed length'),
  ('error.OL074', 'fr', 'L''identifiant d''un élément ne change plus une fois créé.',
   'Refus de renommer la clé d''un contenu'),
  ('error.OL074', 'en', 'An item''s identifier cannot change once it is created.',
   'Refusal to rename the key of a content item'),
  ('error.OL075', 'fr',
   'Le mot de confirmation doit compter de 3 à 40 lettres ou chiffres : les parents le recopient pour supprimer leur compte.',
   'Refus d''un mot de confirmation impossible à recopier'),
  ('error.OL075', 'en',
   'The confirmation word must have 3 to 40 letters or digits: parents copy it to delete their account.',
   'Refusal of a confirmation word that cannot be copied'),
  ('auth.link.title', 'fr', 'Ouvrir ce compte ?',
   'Titre de l''écran affiché après un lien reçu par courriel, avant d''ouvrir le compte'),
  ('auth.link.title', 'en', 'Open this account?',
   'Title of the screen shown after an email link, before the account opens'),
  ('auth.link.body', 'fr', 'Le lien que vous avez suivi ouvre le compte {email}.',
   'Adresse du compte que le lien ouvre'),
  ('auth.link.body', 'en', 'The link you followed opens the account {email}.',
   'Address of the account the link opens'),
  ('auth.link.check', 'fr',
   'Continuez seulement si cette adresse est la vôtre. Sinon, annulez : rien ne changera sur cet appareil.',
   'Consigne sous l''adresse du compte'),
  ('auth.link.check', 'en',
   'Continue only if this address is yours. Otherwise, cancel: nothing will change on this device.',
   'Instruction under the account address'),
  ('auth.link.replaces', 'fr', 'Un autre compte est ouvert sur cet appareil. Continuer le fermera.',
   'Avertissement quand le lien remplacerait la session en cours'),
  ('auth.link.replaces', 'en', 'Another account is open on this device. Continuing will close it.',
   'Warning when the link would replace the current session'),
  ('auth.link.cancelled.title', 'fr', 'Compte non ouvert',
   'Titre de l''écran affiché après avoir refusé d''ouvrir le compte'),
  ('auth.link.cancelled.title', 'en', 'Account not opened',
   'Title of the screen shown after declining to open the account'),
  ('auth.link.cancelled', 'fr',
   'Rien n''a changé sur cet appareil. Ce lien ne peut plus servir : pour ouvrir ce compte plus tard, demandez-en un nouveau.',
   'Confirmation après avoir refusé d''ouvrir le compte'),
  ('auth.link.cancelled', 'en',
   'Nothing has changed on this device. This link can no longer be used: to open this account later, request a new one.',
   'Confirmation after declining to open the account'),
  ('auth.link.again', 'fr', 'Recevoir un nouveau lien',
   'Bouton vers l''écran qui envoie un nouveau lien'),
  ('auth.link.again', 'en', 'Get a new link',
   'Button to the screen that sends a new link'),
  ('auth.reset.mfa.body', 'fr',
   'Votre compte est protégé par un second facteur. Entrez le code de votre application d''authentification, puis choisissez votre mot de passe.',
   'Second facteur demandé avant de choisir un nouveau mot de passe'),
  ('auth.reset.mfa.body', 'en',
   'Your account is protected by a second factor. Enter the code from your authenticator app, then choose your password.',
   'Second factor requested before choosing a new password')
on conflict (key, lang) do nothing;
