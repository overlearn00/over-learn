-- Code parental oublié : la réinitialisation exige une connexion RÉCENTE.
--
-- Le scénario à casser : un enfant a la session de son parent (c'est le cas
-- normal, il joue sur son téléphone). Il ne doit pas pouvoir remplacer le code
-- qui lui interdit l'espace parent. La seule porte de secours demande le mot de
-- passe du compte, et on le vérifie par la fraîcheur du jeton, pas en le
-- relisant nous-mêmes.
--
-- L'âge se lit dans `amr`, la trace d'authentification signée par Supabase, et
-- se compare à l'horloge RÉELLE. Vieillir une connexion dans un test consiste
-- donc à écrire un horodatage passé dans `amr` — plus direct que de décaler
-- l'heure d'un compte de test, et surtout fidèle : c'est bien le serveur
-- d'authentification qui date cet événement.
begin;
create extension if not exists pgtap with schema extensions;

select plan(18);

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

-- Jeton AVEC trace d'authentification, dont on choisit la méthode et la date.
create or replace function pg_temp.claims(p_method text, p_age_seconds integer)
returns void
language sql
as $$
  select set_config(
    'request.jwt.claims',
    json_build_object(
      'sub', '00000000-0000-4000-8000-0000000f0001',
      'role', 'authenticated',
      -- `iat` est délibérément TOUJOURS récent dans ces tests : il est réécrit
      -- à chaque rafraîchissement de jeton. S'il comptait encore, les cas
      -- « connexion ancienne » ci-dessous passeraient, et la fenêtre de
      -- fraîcheur ne vaudrait rien.
      'iat', floor(extract(epoch from now())),
      'amr', json_build_array(
        json_build_object(
          'method', p_method,
          'timestamp', floor(extract(epoch from now())) - p_age_seconds
        )
      )
    )::text,
    true
  );
$$;

set local role authenticated;
select pg_temp.claims('password', 0);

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
  'ok',
  'Le nouveau code est bien celui qui vient d''être posé'
);

select throws_ok(
  $$select public.reset_parent_pin('12')$$,
  '23514',
  null,
  'Un code mal formé est refusé avant toute considération de fraîcheur'
);

-- --- Connexion par un autre moyen accepté ---------------------------------
-- « Se connecter avec Apple » arrivera avec la version iOS. Sans cette
-- méthode, ces comptes n'auraient aucune sortie de secours.
select pg_temp.claims('oauth', 30);

select is(
  public.reset_parent_pin('5555'),
  'ok',
  'Une connexion par fournisseur externe (oauth) ouvre la même porte'
);

-- --- Connexion ancienne ---------------------------------------------------
select pg_temp.claims('password', 600);

select cmp_ok(
  public.auth_login_age_seconds(),
  '>',
  500,
  'Une authentification datée de dix minutes est vue comme telle'
);

select throws_ok(
  $$select public.reset_parent_pin('2222')$$,
  'OL004',
  null,
  'Une connexion de plus de cinq minutes ne peut pas réinitialiser le code (OL004)'
);

select is(
  public.verify_parent_pin('5555'),
  'ok',
  'Le code précédent est toujours en place : le refus n''a rien changé'
);

select throws_ok(
  $$select public.delete_account('00000000-0000-4000-8000-0000000f0001')$$,
  'OL004',
  null,
  'Une connexion ancienne ne peut pas non plus supprimer le compte (OL004)'
);

-- --- `iat` ne rajeunit RIEN -----------------------------------------------
-- Le défaut corrigé par l'audit : `iat` est réécrit à chaque rafraîchissement
-- de jeton, donc toutes les heures au plus tard. S'il servait de repli, une
-- session vieille de trois jours se présenterait comme neuve.
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000f0001',
    'role', 'authenticated',
    'iat', floor(extract(epoch from now()))
  )::text,
  true
);

select is(
  public.auth_login_age_seconds(),
  null,
  'Un jeton SANS amr n''a pas d''âge connu, même avec un iat tout frais'
);

select throws_ok(
  $$select public.reset_parent_pin('3333')$$,
  'OL004',
  null,
  'Un âge inconnu est traité comme une connexion ancienne, jamais comme récente'
);

-- Méthode inconnue : même traitement que l'absence de trace.
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000f0001',
    'role', 'authenticated',
    'amr', json_build_array(
      json_build_object('method', 'refresh_token', 'timestamp', floor(extract(epoch from now())))
    )
  )::text,
  true
);

select is(
  public.auth_login_age_seconds(),
  null,
  'Un rafraîchissement de jeton n''est pas une authentification'
);

select throws_ok(
  $$select public.reset_parent_pin('4444')$$,
  'OL004',
  null,
  'Et il ne permet donc pas de changer le code (OL004)'
);

-- --- Le verrou de quinze minutes tombe à la réinitialisation --------------
select pg_temp.claims('password', 0);

-- Cinq échecs : le compte se verrouille.
select is(public.verify_parent_pin('0000'), 'wrong', 'Premier essai manqué');
select is(
  (select bool_and(public.verify_parent_pin('0000') = 'wrong')
     from generate_series(1, 3)),
  true,
  'Trois essais manqués de plus, le verrou n''est pas encore tombé'
);

-- CELUI QUI VERROUILLE LE DIT (recette du 11 novembre 2026, n° 22). Avant, il
-- rendait `false` comme les autres, et le parent ne l'apprenait qu'au suivant.
select is(
  public.verify_parent_pin('0000'),
  'locked',
  'Le cinquième essai annonce lui-même le verrouillage'
);

-- Et ce qu'il vient d'écrire a SURVÉCU : l'essai suivant est refusé, bon code
-- compris. C'est ce qu'une exception au cinquième essai aurait annulé.
select throws_ok(
  $$select public.verify_parent_pin('5555')$$,
  'OL001',
  null,
  'Le code est verrouillé après cinq échecs, même avec le bon code (OL001)'
);

-- Le mot de passe est une preuve plus forte que le code : la réinitialisation
-- lève le verrou.
select is(
  public.reset_parent_pin('6666'),
  'ok',
  'Une connexion fraîche réinitialise le code malgré le verrouillage, et le lève'
);

select * from finish();
rollback;
