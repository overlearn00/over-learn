-- LES RÈGLES TENUES PAR LA BASE (ADR 0096).
--
-- Chaque règle est éprouvée deux fois : l'accès interdit est TENTÉ et doit échouer,
-- et l'usage légitime des trois clients doit continuer à marcher.
begin;
create extension if not exists pgtap with schema extensions;

select * from no_plan();

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated', 'authenticated',
       mail, '', now(), now(), '', '', '', '', '', '', '', ''
  from (values
    ('00000000-0000-4000-8000-0000000f3a01', 'x1.editeur@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f3a02', 'x1.admin@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f3a03', 'x1.parent@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f3a04', 'x1.voisin@overlearn.test')
  ) as u(id, mail);

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000f3a01', 'editor'),
  ('00000000-0000-4000-8000-0000000f3a02', 'admin');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000f3c01', '00000000-0000-4000-8000-0000000f3a03', 'Nour', 'ce2'),
  ('00000000-0000-4000-8000-0000000f3c02', '00000000-0000-4000-8000-0000000f3a04', 'Sami', 'ce2');

insert into public.themes (slug, label, sort_order, status) values
  ('x1-theme', '{"fr":"Thème X1"}', 970, 'published');

insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status) values
  ('00000000-0000-4000-8000-0000000f3d01', 'x1-publie', 'francais', 'ce2', 'x1-theme',
   '{"fr":"Publié"}', '{"fr":"Un corps."}', 'published');

insert into public.exercises (id, type, subject_code, level_code, content, correct_choice_id, status)
select ('00000000-0000-4000-8000-0000000f3e0' || n)::uuid, 'reformulation', 'francais', 'ce2',
       '{"fr":{"prompt":"Q.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Autre"}],"explanation":"Parce que a."}}',
       'a', case when n = 1 then 'published' else 'draft' end::public.content_status
  from generate_series(1, 2) as n;

insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at) values
  ('00000000-0000-4000-8000-0000000f3501', '00000000-0000-4000-8000-0000000f3c01',
   'practice', 'francais', 'ce2', now());

insert into public.media (id, path, mime_type, byte_size, alt, status) values
  ('00000000-0000-4000-8000-0000000f3f01', 'x1-accueil.jpg', 'image/jpeg', 1024,
   '{"fr":"Image d''accueil"}', 'published'),
  ('00000000-0000-4000-8000-0000000f3f02', 'x1-lecon.jpg', 'image/jpeg', 1024,
   '{"fr":"Image d''une leçon"}', 'published');
insert into storage.objects (bucket_id, name) values
  ('media', 'x1-accueil.jpg'), ('media', 'x1-lecon.jpg');
update public.app_settings set value = '"00000000-0000-4000-8000-0000000f3f01"'
 where key = 'site_hero_media_id';

insert into public.legal_documents (id, doc_type, version, title, body, published_at) values
  ('00000000-0000-4000-8000-0000000f3b01', 'terms', 'x1-en-vigueur',
   '{"fr":"CGU"}', '{"fr":"Corps."}', now()),
  ('00000000-0000-4000-8000-0000000f3b02', 'terms', 'x1-programmee',
   '{"fr":"CGU"}', '{"fr":"Corps."}', now() + interval '10 days'),
  ('00000000-0000-4000-8000-0000000f3b03', 'terms', 'x1-brouillon',
   '{"fr":"CGU"}', '{"fr":"Corps."}', null),
  ('00000000-0000-4000-8000-0000000f3b04', 'privacy', 'x1-confidentialite',
   '{"fr":"RGPD"}', '{"fr":"Corps."}', now());

create function pg_temp.sign_in(p_user text, p_aal text default 'aal1') returns void
language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', p_user, 'role', 'authenticated', 'aal', p_aal,
    'amr', json_build_array(json_build_object('method', 'password',
      'timestamp', extract(epoch from now())::bigint)))::text, true);
$$;

-- ======================================================== le tableau des droits
-- La liste complète, et non quelques exemples : une table ajoutée demain avec un droit
-- de trop fait tomber ces tests.
select set_eq(
  $$select c.relname::text from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v')
       and has_table_privilege('authenticated', c.oid, 'DELETE')$$,
  array['media', 'legal_documents'],
  'Un compte connecté ne supprime directement que des images et des brouillons de textes légaux'
);

select is_empty(
  $$select c.relname, r.role, p.priv
      from pg_class c,
           unnest(array['anon', 'authenticated']) as r(role),
           unnest(array['TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN']) as p(priv)
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm')
       and has_table_privilege(r.role, c.oid, p.priv)$$,
  'Personne ne vide une table ni n''en change la structure'
);

select is_empty(
  $$select c.relname, p.priv
      from pg_class c, unnest(array['INSERT', 'UPDATE', 'DELETE']) as p(priv)
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm')
       and (has_table_privilege('anon', c.oid, p.priv)
            or (p.priv <> 'DELETE' and has_any_column_privilege('anon', c.oid, p.priv)))$$,
  'Un visiteur n''écrit nulle part'
);

select set_eq(
  $$select c.relname::text from pg_class c
     where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm')
       and has_any_column_privilege('anon', c.oid, 'SELECT')$$,
  array['app_settings', 'faq_items', 'languages', 'legal_documents', 'media', 'plans',
        'school_levels', 'subjects', 'ui_strings'],
  'Un visiteur lit ces neuf tables, et aucune autre'
);

select is_empty(
  $$select tablename, policyname from pg_policies
     where schemaname = 'public' and cmd in ('ALL', 'DELETE')
       and tablename in ('exercises', 'badges', 'texts', 'lessons', 'themes', 'subjects',
         'school_levels', 'languages', 'ui_strings', 'avatar_items', 'staff_members',
         'app_settings', 'app_time_offsets')$$,
  'Et aucune politique ne prévoit la suppression directe d''un contenu, d''un rôle ou d''un réglage'
);

-- La liste vient du catalogue : une table modifiable demain sans cette règle fait
-- tomber ce test.
select is_empty(
  $$select c.relname, a.attname
      from pg_constraint as k
      join pg_class as c on c.oid = k.conrelid
      join pg_attribute as a on a.attrelid = c.oid and a.attnum = any (k.conkey)
     where k.contype = 'p' and c.relnamespace = 'public'::regnamespace
       and has_column_privilege('authenticated', c.oid, a.attnum, 'UPDATE')
       and not exists (
         select 1 from pg_trigger as t
          where t.tgrelid = c.oid and t.tgname = c.relname || '_key_frozen' and t.tgenabled = 'O'
            and position(a.attname::bytea in t.tgargs) > 0
       )$$,
  'Aucune clé primaire qu''un client peut écrire ne peut changer de valeur'
);

create table public.x1_future (id integer);
select ok(
  not has_table_privilege('anon', 'public.x1_future', 'SELECT')
  and not has_table_privilege('authenticated', 'public.x1_future', 'SELECT'),
  'Une table créée demain naît fermée'
);

-- ============================================================== un éditeur
set local role authenticated;
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f3a01', 'aal2');

select throws_ok(
  $$delete from public.exercises where id = '00000000-0000-4000-8000-0000000f3e01'$$,
  '42501', null, 'Un éditeur ne supprime pas un exercice directement'
);
select throws_ok(
  $$delete from public.badges where code = (select min(code) from public.badges)$$,
  '42501', null, 'Ni un badge'
);
select throws_ok(
  $$delete from public.texts where id = '00000000-0000-4000-8000-0000000f3d01'$$,
  '42501', null, 'Ni un texte'
);
select throws_ok(
  $$select public.delete_content('exercise', '00000000-0000-4000-8000-0000000f3e01')$$,
  'OL065', null, 'Le chemin prévu refuse un exercice publié'
);
select lives_ok(
  $$select public.delete_content('exercise', '00000000-0000-4000-8000-0000000f3e02')$$,
  'Et supprime un brouillon vierge'
);
select is(
  (select count(*)::int from public.exercises where id = '00000000-0000-4000-8000-0000000f3e02'),
  0, 'Le brouillon a bien disparu'
);

-- Le travail quotidien, lui, n'a pas changé.
select lives_ok(
  $$insert into public.themes (slug, label, sort_order) values ('x1-neuf', '{"fr":"Neuf"}', 971)$$,
  'Un éditeur crée un thème'
);
select results_eq(
  $$update public.themes set label = '{"fr":"Relu"}' where slug = 'x1-neuf' returning slug$$,
  array['x1-neuf'], 'Le modifie'
);
select results_eq(
  $$select status::text from public.themes where slug = 'x1-neuf'$$,
  array['draft'], 'Et le voit en brouillon'
);
select lives_ok(
  $$insert into public.ui_strings (key, lang, value) values ('x1.cle', 'fr', 'Un')
    on conflict (key, lang) do update set value = excluded.value$$,
  'Un texte d''interface s''enregistre comme le font les applications'
);

-- LA CLÉ D'UNE LIGNE NE CHANGE PAS. Rien ne s'efface et rien ne se recopie ailleurs :
-- ce que la clé désigne (réponses, badges gagnés, textes traduits) tient à elle.
create function pg_temp.rekey(p_table text, p_column text, p_value text) returns text
language plpgsql as $$
declare
  v_touched integer;
begin
  execute format(
    'update public.%1$I set %2$I = %3$L where %2$I = (select %2$I from public.%1$I limit 1)',
    p_table, p_column, p_value);
  get diagnostics v_touched = row_count;
  return 'acceptée, lignes : ' || v_touched;
exception when others then
  return sqlstate;
end;
$$;

select is(
  pg_temp.rekey(t, c, v), 'OL074', format('Un éditeur ne change pas la clé de %s (%s)', t, c)
)
  from (values
    ('exercises', 'id', '00000000-0000-4000-8000-0000000f3999'),
    ('texts', 'id', '00000000-0000-4000-8000-0000000f3999'),
    ('lessons', 'id', '00000000-0000-4000-8000-0000000f3999'),
    ('faq_items', 'id', '00000000-0000-4000-8000-0000000f3999'),
    ('media', 'id', '00000000-0000-4000-8000-0000000f3999'),
    ('badges', 'code', 'x1-autre'), ('themes', 'slug', 'x1-autre'),
    ('subjects', 'code', 'x1-autre'), ('school_levels', 'code', 'x1-autre'),
    ('languages', 'code', 'zz'), ('avatar_items', 'key', 'x1-autre'),
    ('ui_strings', 'key', 'x1.autre'), ('ui_strings', 'lang', 'en')
  ) as k(t, c, v);

select lives_ok(
  $$insert into public.ui_strings (key, lang, value) values ('x1.cle', 'fr', 'Deux')
    on conflict (key, lang) do update
      set key = excluded.key, lang = excluded.lang, value = excluded.value$$,
  'L''enregistrement des applications, qui renvoie la clé inchangée, passe toujours'
);
select is(
  (select value from public.ui_strings where key = 'x1.cle' and lang = 'fr'),
  'Deux', 'Et il écrit bien la nouvelle valeur'
);

-- LE MOT QUI CONFIRME LA SUPPRESSION D'UN COMPTE reste un mot qu'on peut recopier.
select throws_ok(
  format($$update public.ui_strings set value = %L where key = 'settings.delete.keyword'$$, v),
  'OL075', null, format('Mot de confirmation refusé : [%s]', v)
)
  from (values ('OK'), ('  A  '), (E'SUP\nPRIMER'), (E'SUPPRIMER\u00a0'), (repeat('A', 41)))
    as w(v);
select throws_ok(
  $$update public.ui_strings set value = ' ' where key = 'settings.delete.keyword'$$,
  '23514', null, 'Ni un mot vide'
);
select lives_ok(
  $$update public.ui_strings set value = 'TOUT EFFACER'
     where key = 'settings.delete.keyword' and lang = 'fr'$$,
  'Un autre mot, ou deux, se choisissent librement'
);

-- ============================================================ l'administration
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f3a02', 'aal2');

select throws_ok(
  $$insert into public.staff_members (user_id, role)
    values ('00000000-0000-4000-8000-0000000f3a03', 'editor')$$,
  '42501', null, 'Un rôle ne s''écrit pas directement'
);
select throws_ok(
  $$delete from public.app_settings where key = 'support_email'$$,
  '42501', null, 'Un réglage ne se supprime pas'
);
select throws_ok(
  $$insert into public.app_time_offsets (parent_id, offset_seconds)
    values ('00000000-0000-4000-8000-0000000f3a03', 60)$$,
  '42501', null, 'Une heure simulée ne s''écrit pas directement'
);
select lives_ok(
  $$select public.grant_staff_role('x1.parent@overlearn.test', 'support')$$,
  'Un rôle se donne par la fonction prévue'
);
select results_eq(
  $$select role::text from public.staff_members
     where user_id = '00000000-0000-4000-8000-0000000f3a03'$$,
  array['support'], 'L''administration le lit'
);
select lives_ok(
  $$select public.revoke_staff_role('00000000-0000-4000-8000-0000000f3a03')$$,
  'Et se retire de même'
);
select results_eq(
  $$update public.app_settings set value = '8' where key = 'subscription_trial_days' returning key$$,
  array['subscription_trial_days'], 'Un réglage se modifie'
);
select lives_ok(
  $$select count(*) from public.account_deletion_events$$,
  'Le registre des suppressions de compte se lit'
);
select throws_ok(
  $$insert into public.account_deletion_events (children_count, deleted_by) values (0, 'admin')$$,
  '42501', null, 'Et ne s''écrit pas'
);

-- ------------------------------------------------------------- textes légaux
select throws_ok(
  $$update public.legal_documents set published_at = '2099-01-01'
     where id = '00000000-0000-4000-8000-0000000f3b01'$$,
  'OL037', null, 'Un texte en vigueur garde sa date de publication'
);
select throws_ok(
  $$delete from public.legal_documents where id = '00000000-0000-4000-8000-0000000f3b01'$$,
  'OL037', null, 'Et ne se supprime pas'
);
select throws_ok(
  $$update public.legal_documents set created_at = '2020-01-01'
     where id = '00000000-0000-4000-8000-0000000f3b01'$$,
  'OL037', null, 'Aucune de ses colonnes ne change'
);
select throws_ok(
  $$insert into public.legal_documents (doc_type, version, title, body, published_at)
    values ('terms', 'x1-directe', '{"fr":"T"}', '{"fr":"C"}', now() + interval '1 day')$$,
  '42501', null, 'Une version naît brouillon'
);
select throws_ok(
  $$update public.legal_documents set published_at = '2020-01-01'
     where id = '00000000-0000-4000-8000-0000000f3b03'$$,
  '42501', null, 'Une publication ne se date pas du passé'
);
select results_eq(
  $$update public.legal_documents set body = '{"fr":"Relu."}', published_at = now() + interval '20 days'
     where id = '00000000-0000-4000-8000-0000000f3b02' returning version$$,
  array['x1-programmee'], 'Une publication à venir se corrige et se reporte'
);
select results_eq(
  $$update public.legal_documents set published_at = null
     where id = '00000000-0000-4000-8000-0000000f3b02' returning version$$,
  array['x1-programmee'], 'S''annule'
);
select results_eq(
  $$delete from public.legal_documents
     where id in ('00000000-0000-4000-8000-0000000f3b02', '00000000-0000-4000-8000-0000000f3b03')
     returning version$$,
  $$values ('x1-programmee'), ('x1-brouillon')$$, 'Et se supprime, comme un brouillon'
);
reset role;
select throws_ok(
  $$delete from public.legal_documents where id = '00000000-0000-4000-8000-0000000f3b01'$$,
  'OL037', null, 'La règle vaut aussi pour le propriétaire de la base'
);

-- ================================================================= un parent
set local role authenticated;
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f3a03');

select throws_ok(
  $$insert into public.consents (parent_id, consented_at, terms_version, privacy_version)
    values ('00000000-0000-4000-8000-0000000f3a03', '2020-01-01', 'inventee', 'inventee')$$,
  '42501', null, 'Un consentement ne s''écrit pas directement'
);
select throws_ok(
  $$insert into public.consents (parent_id, child_id, terms_version, privacy_version)
    values ('00000000-0000-4000-8000-0000000f3a03', '00000000-0000-4000-8000-0000000f3c02', 'v', 'v')$$,
  '42501', null, 'Ni au nom de l''enfant d''une autre famille'
);
select throws_ok(
  $$select public.record_consent('inventee', 'inventee')$$,
  'OL005', null, 'La fonction refuse une version qui n''est pas en vigueur'
);
select is(
  public.record_consent('x1-en-vigueur', 'x1-confidentialite'), 'ok',
  'Et enregistre celles qui le sont'
);
select results_eq(
  $$select consented_at, terms_version, privacy_version from public.consents$$,
  $$values (now(), 'x1-en-vigueur'::text, 'x1-confidentialite'::text)$$,
  'À la date du serveur'
);

-- ------------------------------------------------------------------ le profil
select is(public.set_parent_pin('7391'), 'ok', 'Le parent choisit son code');
select throws_ok(
  $$update public.children set avatar = '{"x":"y"}'
     where id = '00000000-0000-4000-8000-0000000f3c01'$$,
  '42501', null, 'L''avatar ne s''écrit pas directement'
);
select throws_ok(
  $$insert into public.children (parent_id, first_name, level_code, avatar)
    values ('00000000-0000-4000-8000-0000000f3a03', 'Lina', 'ce2', '{"x":"y"}')$$,
  '42501', null, 'Ni à la création du profil'
);
select throws_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-0000000f3c01', '{"x":"y"}')$$,
  'OL016', null, 'La fonction refuse une pièce inconnue'
);
select lives_ok(
  $$select public.set_child_avatar('00000000-0000-4000-8000-0000000f3c01',
      (select jsonb_build_object(category, key) from public.avatar_items
        where status = 'published' and unlock_badge_code is null order by key limit 1))$$,
  'Et accepte une pièce débloquée'
);
select lives_ok(
  $$insert into public.children (parent_id, first_name, level_code)
    values ('00000000-0000-4000-8000-0000000f3a03', 'Lina', 'ce2')$$,
  'Un profil se crée comme le font les trois clients'
);
select results_eq(
  $$update public.children set first_name = 'Nour-Aya', level_code = 'cm1'
     where id = '00000000-0000-4000-8000-0000000f3c01' returning first_name$$,
  array['Nour-Aya'], 'Et se modifie'
);
select throws_ok(
  $$update public.children set first_name = 'Nour' || repeat(' ', 100)
     where id = '00000000-0000-4000-8000-0000000f3c01'$$,
  'OL073', null, 'Un prénom est borné, espaces compris'
);
select throws_ok(
  $$update public.parents set display_name = repeat('a', 101)$$,
  'OL073', null, 'Le nom affiché est borné'
);
select results_eq(
  $$update public.parents set display_name = repeat('a', 100), locale = 'en'
     where id = '00000000-0000-4000-8000-0000000f3a03' returning length(display_name)$$,
  array[100], 'Cent caractères passent'
);
select throws_ok(
  $$update public.parents set notification_prefs = '{"in_app":true,"note":"x"}'$$,
  '23514', null, 'Les préférences de notification n''ont que deux clés'
);
select throws_ok(
  $$update public.parents set notification_prefs = '{"in_app":"oui"}'$$,
  '23514', null, 'Et deux valeurs'
);
select results_eq(
  $$update public.parents set notification_prefs = '{"in_app":false,"email":false}'
     where id = '00000000-0000-4000-8000-0000000f3a03' returning notification_prefs ->> 'in_app'$$,
  array['false'], 'L''écran des messages enregistre toujours son choix'
);

-- Un nom plus long que la borne, déjà rangé : il ne bloque pas le reste du compte.
reset role;
alter table public.parents disable trigger parents_bound_free_values;
update public.parents set display_name = repeat('b', 300)
 where id = '00000000-0000-4000-8000-0000000f3a03';
alter table public.parents enable trigger parents_bound_free_values;
set local role authenticated;
select results_eq(
  $$update public.parents set display_name = repeat('b', 300), locale = 'fr'
     where id = '00000000-0000-4000-8000-0000000f3a03' returning locale$$,
  array['fr'], 'Un ancien nom trop long n''empêche pas de changer de langue'
);

-- ------------------------------------------------------------------ répondre
select throws_ok(
  $$select public.record_attempt('00000000-0000-4000-8000-0000000f3501',
      '00000000-0000-4000-8000-0000000f3e01', 'a', 1)$$,
  'OL012', null, 'Une question qui n''existe pas ne se répond pas'
);
select throws_ok(
  $$select public.record_attempt('00000000-0000-4000-8000-0000000f3501',
      '00000000-0000-4000-8000-0000000f3e01', null, 7, 0, null, 'skipped')$$,
  'OL012', null, 'Et ne se saute pas'
);
select throws_ok(
  $$select public.record_attempt('00000000-0000-4000-8000-0000000f3501',
      '00000000-0000-4000-8000-0000000f3e01', repeat('a', 101))$$,
  'OL073', null, 'Une réponse est un identifiant de choix, pas un texte'
);
select is(
  public.record_attempt('00000000-0000-4000-8000-0000000f3501',
    '00000000-0000-4000-8000-0000000f3e01', 'b', 0) ->> 'tries_left',
  '1', 'La question de l''exercice se répond, et l''essai compte'
);
select is(
  public.record_attempt('00000000-0000-4000-8000-0000000f3501',
    '00000000-0000-4000-8000-0000000f3e01', 'a') ->> 'is_correct',
  'true', 'Le numéro reste facultatif'
);
select throws_ok(
  $$select public.end_attempt_session('00000000-0000-4000-8000-0000000f3501',
      jsonb_build_object('x', repeat('a', 3000)))$$,
  'OL073', null, 'Le résultat d''une série est borné'
);
select lives_ok(
  $$select public.end_attempt_session('00000000-0000-4000-8000-0000000f3501', '{}')$$,
  'Une série se termine comme avant'
);

-- Avec un compte, le contenu publié se lit toujours.
select is(
  (select count(*)::int from public.texts where slug = 'x1-publie'), 1,
  'Un parent connecté lit un texte publié'
);
select is(
  (select count(*)::int from public.media where path like 'x1-%'), 2,
  'Et les images publiées'
);

-- ================================================================ un visiteur
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);

select throws_ok(format('select 1 from public.%I limit 1', name), '42501', null,
  format('Sans compte, %s ne se lit pas', name))
  from unnest(array['exercises', 'texts', 'lessons', 'badges', 'themes', 'avatar_items']) as name;

select lives_ok(format('select 1 from public.%I limit 1', name),
  format('Sans compte, %s se lit', name))
  from unnest(array['ui_strings', 'languages', 'legal_documents', 'subjects', 'school_levels',
                    'plans', 'faq_items', 'app_settings']) as name;

select results_eq(
  $$select path from public.media$$, array['x1-accueil.jpg'],
  'Sans compte, une seule image se lit : celle de l''accueil'
);
select results_eq(
  $$select name from storage.objects$$, array['x1-accueil.jpg'],
  'Et un seul fichier'
);

select * from finish();
rollback;
