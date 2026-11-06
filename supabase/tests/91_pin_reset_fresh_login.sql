-- Code parental oublié : la réinitialisation exige une connexion RÉCENTE.
--
-- Le scénario à casser : un enfant a la session de son parent (c'est le cas
-- normal, il joue sur son téléphone). Il ne doit pas pouvoir remplacer le code
-- qui lui interdit l'espace parent. La seule porte de secours demande le mot de
-- passe du compte, et on le vérifie par la fraîcheur du jeton, pas en le
-- relisant nous-mêmes.
--
-- Le temps est simulé par app_now : avancer l'heure d'un compte de test vieillit
-- la connexion. Aucun test n'attend cinq minutes.
begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values (
  '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000f0001',
  'authenticated', 'authenticated', 'phase1.code@overlearn.test', '', now(), now(),
  '', '', '', '', '', '', '', ''
);

-- Compte de test : c'est ce qui autorise le décalage d'heure.
update public.parents set is_test_account = true
 where id = '00000000-0000-4000-8000-0000000f0001';

insert into public.app_time_offsets (parent_id, offset_seconds)
values ('00000000-0000-4000-8000-0000000f0001', 0);

-- Jeton AVEC trace d'authentification par mot de passe, émis maintenant.
create or replace function pg_temp.claims(p_login_epoch numeric)
returns void
language sql
as $$
  select set_config(
    'request.jwt.claims',
    json_build_object(
      'sub', '00000000-0000-4000-8000-0000000f0001',
      'role', 'authenticated',
      'iat', p_login_epoch,
      'amr', json_build_array(
        json_build_object('method', 'password', 'timestamp', p_login_epoch)
      )
    )::text,
    true
  );
$$;

set local role authenticated;
select pg_temp.claims(floor(extract(epoch from now())));

-- --- Connexion fraîche ----------------------------------------------------
select cmp_ok(
  public.auth_login_age_seconds(),
  '<',
  10,
  'Une connexion qui vient d''avoir lieu est jeune de quelques secondes'
);

select is(
  public.reset_parent_pin('1111'),
  'ok',
  'Avec une connexion fraîche, le code se réinitialise sans connaître l''ancien'
);

select is(
  public.verify_parent_pin('1111'),
  true,
  'Le nouveau code est bien celui qui vient d''être posé'
);

select throws_ok(
  $$select public.reset_parent_pin('12')$$,
  '23514',
  null,
  'Un code mal formé est refusé avant toute considération de fraîcheur'
);

-- --- Connexion devenue ancienne -------------------------------------------
-- On avance l'heure applicative de dix minutes : la connexion a donc dix
-- minutes d'âge, sans que personne n'ait attendu.
reset role;
update public.app_time_offsets set offset_seconds = 600
 where parent_id = '00000000-0000-4000-8000-0000000f0001';

set local role authenticated;
select pg_temp.claims(floor(extract(epoch from now())));

select cmp_ok(
  public.auth_login_age_seconds(),
  '>',
  500,
  'Le décalage du compte de test vieillit la connexion'
);

select throws_ok(
  $$select public.reset_parent_pin('2222')$$,
  'OL004',
  null,
  'Une connexion de plus de cinq minutes ne peut pas réinitialiser le code (OL004)'
);

select is(
  public.verify_parent_pin('1111'),
  true,
  'Le code précédent est toujours en place : le refus n''a rien changé'
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-0000000f0001')$$,
  'OL004',
  null,
  'Une connexion ancienne ne peut pas non plus supprimer le compte (OL004)'
);

-- --- Jeton sans trace d'authentification ----------------------------------
-- Cas du jeton minimal : on refuse, plutôt que de considérer « frais par
-- défaut ». Un doute sur la fraîcheur doit fermer la porte, pas l'ouvrir.
reset role;
update public.app_time_offsets set offset_seconds = 0
 where parent_id = '00000000-0000-4000-8000-0000000f0001';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000f0001',
    'role', 'authenticated'
  )::text,
  true
);

select is(
  public.auth_login_age_seconds(),
  null,
  'Sans amr ni iat, l''âge de la connexion est inconnu'
);

select throws_ok(
  $$select public.reset_parent_pin('3333')$$,
  'OL004',
  null,
  'Un âge de connexion inconnu est traité comme une connexion ancienne'
);

-- --- Le verrou de quinze minutes tombe à la réinitialisation --------------
select pg_temp.claims(floor(extract(epoch from now())));

-- Cinq échecs : le compte se verrouille.
select is(public.verify_parent_pin('0000'), false, 'Premier essai manqué');
select is(
  (select bool_or(public.verify_parent_pin('0000'))
     from generate_series(1, 4)),
  false,
  'Quatre essais manqués de plus'
);

select throws_ok(
  $$select public.verify_parent_pin('1111')$$,
  'OL001',
  null,
  'Le code est verrouillé après cinq échecs, même avec le bon code (OL001)'
);

-- Le mot de passe est une preuve plus forte que le code : la réinitialisation
-- lève le verrou.
select is(
  public.reset_parent_pin('4444'),
  'ok',
  'Une connexion fraîche réinitialise le code malgré le verrouillage, et le lève'
);

select * from finish();
rollback;
