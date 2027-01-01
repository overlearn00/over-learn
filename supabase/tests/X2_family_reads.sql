-- L'ÉQUIPE LIT UNE FAMILLE PAR `find_family`, ET PAR RIEN D'AUTRE (ADR 0097).
--
-- Chaque rôle TENTE la lecture directe et ne reçoit que SA famille ; le chemin
-- prévu, lui, rend l'état du compte et inscrit qui a regardé quoi.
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
    ('00000000-0000-4000-8000-0000000f4a01', 'x2.admin@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f4a02', 'x2.assistance@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f4a03', 'x2.edition@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f4a04', 'x2.tutorat@overlearn.test'),
    ('00000000-0000-4000-8000-0000000f4a09', 'x2.famille@overlearn.test')
  ) as u(id, mail);

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000f4a01', 'admin'),
  ('00000000-0000-4000-8000-0000000f4a02', 'support'),
  ('00000000-0000-4000-8000-0000000f4a03', 'editor'),
  ('00000000-0000-4000-8000-0000000f4a04', 'tutor');

-- Cinq comptes identiques : chaque membre de l'équipe est aussi parent. Comptes de test,
-- pour pouvoir porter une heure simulée.
update public.parents set is_test_account = true
 where id in (select id from auth.users where email like 'x2.%');
insert into public.children (parent_id, first_name, level_code)
select id, 'Enfant', 'ce2' from auth.users where email like 'x2.%';
insert into public.consents (parent_id, consented_at, terms_version, privacy_version)
select id, now(), 'x2', 'x2' from auth.users where email like 'x2.%';
insert into public.parent_pin_attempts (parent_id, failed_count)
select id, 1 from auth.users where email like 'x2.%'
on conflict (parent_id) do update set failed_count = 1;
insert into public.app_time_offsets (parent_id, offset_seconds)
select id, 60 from auth.users where email like 'x2.%';
insert into public.attempt_sessions (child_id, kind, subject_code, level_code, started_at)
select c.id, 'practice', 'francais', 'ce2', now()
  from public.children as c join auth.users as u on u.id = c.parent_id where u.email like 'x2.%';

create function pg_temp.sign_in(p_user text, p_aal text) returns void
language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', p_aal)::text, true);
$$;

-- Ce que la session lit d'une table : ses lignes, et celles des autres.
create function pg_temp.reads(p_table text, p_owner text) returns text
language plpgsql as $$
declare
  v_own integer;
  v_others integer;
begin
  execute format(
    'select count(*) filter (where %1$s = auth.uid()), count(*) filter (where %1$s <> auth.uid()) from public.%2$I',
    p_owner, p_table) into v_own, v_others;
  return format('siennes %s, autres %s', v_own, v_others);
exception when insufficient_privilege then
  return 'fermée';
end;
$$;

create temp table x2_reads (role_name text, aal text, table_name text, expected text, got text);
create temp table x2_matrix as
  select s.*, t.*
    from (values
      ('admin', '00000000-0000-4000-8000-0000000f4a01', 'aal2'),
      ('admin', '00000000-0000-4000-8000-0000000f4a01', 'aal1'),
      ('support', '00000000-0000-4000-8000-0000000f4a02', 'aal2'),
      ('editor', '00000000-0000-4000-8000-0000000f4a03', 'aal2'),
      ('tutor', '00000000-0000-4000-8000-0000000f4a04', 'aal2')
    ) as s(role_name, user_id, aal)
    cross join (values
      ('parents', 'id', 'siennes 1, autres 0'),
      ('children', 'parent_id', 'siennes 1, autres 0'),
      ('consents', 'parent_id', 'siennes 1, autres 0'),
      ('app_time_offsets', 'parent_id', 'siennes 1, autres 0'),
      ('attempt_sessions',
       '(select c.parent_id from public.children as c where c.id = child_id)', 'siennes 1, autres 0'),
      ('parent_pin_attempts', 'parent_id', 'fermée')
    ) as t(table_name, owner_expression, expected);
grant select on x2_matrix to authenticated;
grant insert, select on x2_reads to authenticated;

set local role authenticated;
do $$
declare
  v record;
begin
  for v in select * from x2_matrix loop
    perform pg_temp.sign_in(v.user_id, v.aal);
    insert into x2_reads
    values (v.role_name, v.aal, v.table_name, v.expected, pg_temp.reads(v.table_name, v.owner_expression));
  end loop;
end;
$$;

select is(got, expected, format('%s (%s) lit %s comme un parent', role_name, aal, table_name))
  from x2_reads;

-- Sa famille à soi se modifie toujours.
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f4a02', 'aal2');
select results_eq(
  $$update public.children set first_name = 'Nour' returning first_name$$,
  array['Nour'], 'Un membre de l''équipe modifie le profil de son enfant, et de lui seul'
);
select is(
  jsonb_array_length(public.children_for_device()), 1, 'Et retrouve son enfant à l''ouverture'
);

-- ============================================================ le chemin prévu
select is(
  public.find_family('x2.famille@overlearn.test') ->> 'parent_id',
  '00000000-0000-4000-8000-0000000f4a09', 'L''assistance ouvre un dossier par son adresse'
);
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f4a01', 'aal2');
select is(
  public.find_family('x2.famille@overlearn.test') ->> 'parent_id',
  '00000000-0000-4000-8000-0000000f4a09', 'L''administration aussi'
);
select results_eq(
  $$select actor_id::text from public.admin_audit_log
     where action = 'family_viewed' and entity_id = '00000000-0000-4000-8000-0000000f4a09'
     order by 1$$,
  array['00000000-0000-4000-8000-0000000f4a01', '00000000-0000-4000-8000-0000000f4a02'],
  'Le journal dit qui a regardé, et quel dossier'
);

select pg_temp.sign_in('00000000-0000-4000-8000-0000000f4a01', 'aal1');
select throws_ok(
  $$select public.find_family('x2.famille@overlearn.test')$$,
  'OL033', null, 'Sans second facteur, aucun dossier'
);
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f4a03', 'aal2');
select throws_ok(
  $$select public.find_family('x2.famille@overlearn.test')$$,
  'OL033', null, 'Un éditeur n''ouvre aucun dossier'
);
select pg_temp.sign_in('00000000-0000-4000-8000-0000000f4a04', 'aal2');
select throws_ok(
  $$select public.find_family('x2.famille@overlearn.test')$$,
  'OL033', null, 'Un tuteur non plus'
);

-- ============================================================== et pour demain
-- Le catalogue, et non une liste : une table de famille ajoutée plus tard avec une
-- lecture d'équipe fait tomber ce test.
reset role;
select is_empty(
  $$select p.tablename, p.policyname
      from pg_policies as p
     where p.schemaname = 'public'
       and (p.tablename = 'parents' or exists (
         select 1 from information_schema.columns as c
          where c.table_schema = 'public' and c.table_name = p.tablename
            and c.column_name in ('parent_id', 'child_id')))
       and concat(p.qual, p.with_check) ~ 'staff'$$,
  'Aucune politique n''ouvre une table de famille à l''équipe'
);
-- Une fonction d'équipe qui touche aux familles se décide : elle s'ajoute ici.
select results_eq(
  $$select p.proname::text collate "default" from pg_proc as p
     where p.pronamespace = 'public'::regnamespace
       and has_function_privilege('authenticated', p.oid, 'execute')
       and p.prosrc ~ 'is_staff'
       and p.prosrc ~ 'public\.(parents|children|consents|attempts|attempt_sessions|student_badges|subscriptions|notifications|avatar_messages|reading_progress)'
     order by 1$$,
  array[
    'app_now',                 -- une heure, simulée pour un compte de test seulement
    'children_count_by_level', -- des nombres
    'content_delete_check',    -- un refus
    'delete_account',          -- une suppression, inscrite à son propre journal
    'find_family',             -- le dossier, journalisé
    'reset_test_family', 'set_test_time_offset', 'setup_test_family',
    'test_child_view', 'test_families' -- comptes de test seulement
  ],
  'Les fonctions d''équipe qui touchent aux familles sont celles-ci'
);

select * from finish();
rollback;
