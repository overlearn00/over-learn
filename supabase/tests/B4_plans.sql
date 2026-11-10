-- LES FORMULES D'ABONNEMENT : qui les lit, qui les écrit.
--
-- Un prix est un engagement envers les familles. Ces tests cherchent à :
--   * lire une formule en préparation sans être administrateur ;
--   * écrire une formule en étant parent, visiteur ou éditeur ;
--   * mettre en vente une formule sans montant ;
--   * changer un prix sans laisser de trace au journal ;
--   * supprimer une formule (elle se retire de la vente, elle ne disparaît pas) ;
--   * changer la clé du prix Stripe une fois un prix créé.
begin;
create extension if not exists pgtap with schema extensions;

select plan(19);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b4a01',
   'authenticated', 'authenticated', 'b4.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b4a02',
   'authenticated', 'authenticated', 'b4.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b4a03',
   'authenticated', 'authenticated', 'b4.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000b4a02', 'editor'),
  ('00000000-0000-4000-8000-0000000b4a03', 'admin');

insert into public.plans (code, name, amount_cents, is_active, sort_order) values
  ('b4-en-vente', '{"fr": "En vente"}', 1000, true, 90),
  ('b4-en-preparation', '{"fr": "En préparation"}', null, false, 91);

-- ======================================================================
-- 1. Un VISITEUR
-- ======================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

select is(
  (select count(*)::int from public.plans where code like 'b4-%'),
  1,
  'Un visiteur lit la formule en vente, et elle seule'
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents) values ('b4-visiteur', '{"fr":"X"}', 1)$$,
  '42501',
  null,
  'Un visiteur n''écrit pas de formule'
);

-- ======================================================================
-- 2. Un PARENT
-- ======================================================================
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b4a01', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.plans where code = 'b4-en-preparation'),
  0,
  'Un parent ne lit pas une formule en préparation, même par son code'
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents) values ('b4-parent', '{"fr":"X"}', 1)$$,
  '42501',
  null,
  'Un parent ne crée pas de formule'
);

-- Une mise à jour hors politique ne lève pas d'erreur : elle ne touche AUCUNE
-- ligne. C'est le résultat qui se vérifie, plus bas, en tant que postgres.
update public.plans set amount_cents = 1 where code = 'b4-en-vente';

select throws_ok(
  $$delete from public.plans where code = 'b4-en-vente'$$,
  '42501',
  null,
  'Un parent ne supprime pas de formule'
);

-- ======================================================================
-- 3. Un ÉDITEUR — membre d'équipe, mais pas administrateur
-- ======================================================================
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b4a02', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents) values ('b4-editeur', '{"fr":"X"}', 1)$$,
  '42501',
  null,
  'Un éditeur ne crée pas de formule : un prix est réservé aux administrateurs'
);

update public.plans set amount_cents = 2 where code = 'b4-en-vente';

reset role;
select is(
  (select amount_cents from public.plans where code = 'b4-en-vente'),
  1000,
  'Ni le parent ni l''éditeur n''ont changé le prix, ni supprimé la formule'
);

-- ======================================================================
-- 4. Un ADMINISTRATEUR, second facteur franchi
-- ======================================================================
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b4a03', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  (select count(*)::int from public.plans where code like 'b4-%'),
  2,
  'Un administrateur voit aussi la formule en préparation'
);

select lives_ok(
  $$update public.plans set amount_cents = 1200 where code = 'b4-en-vente'$$,
  'Un administrateur change un prix'
);

select throws_ok(
  $$update public.plans set is_active = true where code = 'b4-en-preparation'$$,
  '23514',
  null,
  'Une formule sans montant ne se met pas en vente : un prix « à confirmer » ne s''affiche jamais à une famille'
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents) values ('b4-sans-fr', '{"en":"No French"}', 1)$$,
  '23514',
  null,
  'Le nom français est obligatoire : c''est la langue de repli'
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents, stripe_lookup_key)
    values ('b4-cle', '{"fr":"Clé"}', 1, 'Clé Invalide!')$$,
  '23514',
  null,
  'Une clé de prix Stripe mal formée est refusée'
);

select throws_ok(
  $$insert into public.plans (code, name, amount_cents, trial_days)
    values ('b4-essai', '{"fr":"Essai"}', 1, 400)$$,
  '23514',
  null,
  'Un essai Stripe hors bornes est refusé'
);

-- Supprimer : refusé MÊME à un administrateur. Une formule supprimée laisserait
-- chez Stripe un prix actif et des abonnés rattachés à une formule disparue.
select throws_ok(
  $$delete from public.plans where code = 'b4-en-preparation'$$,
  '42501',
  null,
  'Même un administrateur ne supprime pas une formule : il la retire de la vente'
);

-- La clé du prix Stripe tant qu'AUCUN prix n'existe : elle se corrige encore.
select lives_ok(
  $$update public.plans set stripe_lookup_key = 'b4_cle_avant' where code = 'b4-en-vente'$$,
  'Avant tout prix Stripe, la clé se corrige librement'
);

-- Un prix Stripe est créé (c'est la synchronisation qui l'écrit).
update public.plans set stripe_price_id = 'price_b4_test' where code = 'b4-en-vente';

select throws_ok(
  $$update public.plans set stripe_lookup_key = 'b4_cle_apres' where code = 'b4-en-vente'$$,
  'OL060',
  null,
  'Une fois un prix Stripe créé, la clé est gelée : l''ancien prix resterait actif sous l''ancienne clé'
);

select lives_ok(
  $$update public.plans set amount_cents = 1300, stripe_lookup_key = 'b4_cle_avant'
     where code = 'b4-en-vente'$$,
  'Le reste se modifie toujours, et réécrire la MÊME clé ne bloque rien'
);

-- ======================================================================
-- 5. Le journal
-- ======================================================================
reset role;

-- Dans une transaction, `now()` est figé : toutes les lignes du journal ont la
-- même date. On cherche donc LA ligne attendue, pas « la dernière ».
select ok(
  exists (
    select 1 from public.admin_audit_log
     where entity_type = 'plan' and entity_id = 'b4-en-vente' and action = 'plan_updated'
       and details -> 'amount_cents' ->> 'to' = '1300'
  ),
  'Le changement de prix est au journal, avec la nouvelle valeur'
);

select ok(
  exists (
    select 1 from public.admin_audit_log
     where entity_type = 'plan' and entity_id = 'b4-en-vente' and action = 'plan_updated'
       and details -> 'amount_cents' ->> 'to' = '1300'
       and actor_id = '00000000-0000-4000-8000-0000000b4a03'::uuid
  ),
  'Et il dit QUI l''a changé'
);

select * from finish();
rollback;
