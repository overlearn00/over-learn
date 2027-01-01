-- Un seul abonnement par famille, et une résiliation qui ne se perd pas (ADR 0098).
--
-- Chaque règle se joue contre la base : l'ordre des lectures, l'abonnement qui compte,
-- le verrou d'ouverture, et la demande laissée par une suppression.
begin;
create extension if not exists pgtap with schema extensions;

select plan(46);

-- ------------------------------------------------------------- décor
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', ('00000000-0000-4000-8000-0000000f100' || n)::uuid,
       'authenticated', 'authenticated', 'contrat.' || n || '@overlearn.test', '', now(), now()
  from generate_series(1, 4) as n;

create function pg_temp.agir(p_user text, p_aal text default 'aal2') returns void
language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', p_user, 'role', 'authenticated', 'aal', p_aal,
    'iat', floor(extract(epoch from now())),
    'amr', json_build_array(json_build_object(
      'method', 'password', 'timestamp', floor(extract(epoch from now()))))
  )::text, true);
$$;

-- Une lecture de Stripe, comme le serveur la présente.
create function pg_temp.lire(
  p_ticket bigint, p_parent text, p_id text, p_status text,
  p_created timestamptz default now(), p_end timestamptz default now() + interval '20 days',
  p_cancel timestamptz default null, p_customer text default 'cus_1'
) returns text language sql as $$
  select public.apply_stripe_subscription(p_ticket, p_parent::uuid, jsonb_build_object(
    'id', p_id, 'customer', p_customer, 'status', p_status, 'created', p_created,
    'price_lookup_key', 'overlearn_famille_mensuel', 'plan_code', 'famille-mensuel',
    'amount_cents', 790, 'currency', 'eur', 'billing_interval', 'month',
    'current_period_end', p_end, 'cancel_at', p_cancel, 'trial_end', null));
$$;

\set p1 '00000000-0000-4000-8000-0000000f1001'
\set p2 '00000000-0000-4000-8000-0000000f1002'
\set p3 '00000000-0000-4000-8000-0000000f1003'
\set p4 '00000000-0000-4000-8000-0000000f1004'

-- ============================================================ rien pour un client
select is(
  (select count(*)::int
     from unnest(array['stripe_customers', 'stripe_subscriptions', 'stripe_cancellations', 'billing_alerts']) as t,
          unnest(array['anon', 'authenticated']) as r,
          unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE']) as p
    where has_table_privilege(r, 'public.' || t, p)),
  0, 'Aucun client ne lit ni n''écrit les tables du paiement');

select is(
  (select count(*)::int
     from unnest(array[
            'stripe_sync_ticket()', 'apply_stripe_subscription(bigint, uuid, jsonb)',
            'project_subscription(uuid)', 'claim_checkout(uuid)',
            'attach_stripe_customer(uuid, uuid, text)', 'finish_checkout(uuid, uuid)',
            'claim_stripe_cancellations(integer)', 'request_stripe_cancellation()',
            'stripe_status_is_live(text)']) as f,
          unnest(array['anon', 'authenticated']) as r
    where has_function_privilege(r, 'public.' || f, 'EXECUTE')),
  0, 'Ni n''appelle les fonctions du serveur');

select ok(
  has_function_privilege('service_role', 'public.apply_stripe_subscription(bigint, uuid, jsonb)', 'EXECUTE'),
  'Le serveur, lui, le peut');

-- ========================================================= l'ordre des lectures
select is(pg_temp.lire(10, :'p1', 'sub_a', 'active'), 'applied', 'Une première lecture s''écrit');
select is(
  (select status::text || ' ' || amount_cents || ' ' || currency from public.subscriptions where parent_id = :'p1'),
  'active 790 EUR', 'Et l''abonnement de la famille en découle, avec le prix payé');

select is(pg_temp.lire(12, :'p1', 'sub_a', 'canceled'), 'applied', 'Une lecture plus récente la remplace');
select is(pg_temp.lire(11, :'p1', 'sub_a', 'active'), 'stale', 'Une lecture commencée avant est refusée');
select is(
  (select status::text from public.subscriptions where parent_id = :'p1'),
  'canceled', 'L''état le plus récent reste');
select ok(
  public.stripe_sync_ticket() < public.stripe_sync_ticket(),
  'Deux tickets se suivent toujours');

-- ========================================================= l'abonnement qui compte
select is(
  pg_temp.lire(20, :'p1', 'sub_b', 'active', now() + interval '1 hour'),
  'applied', 'La famille se réabonne');
select is(
  pg_temp.lire(21, :'p1', 'sub_a', 'canceled', now()),
  'applied', 'Un événement arrive encore sur l''ancien contrat');
select is(
  (select stripe_subscription_id from public.subscriptions where parent_id = :'p1'),
  'sub_b', 'Le contrat courant n''est pas écrasé');

select is(
  (select count(*)::int from public.billing_alerts where parent_id = :'p1' and resolved_at is null),
  0, 'Un contrat terminé et un contrat en cours ne sont pas un doublon');

select pg_temp.lire(22, :'p1', 'sub_c', 'active', now() + interval '2 hours');
select is(
  (select count(*)::int from public.billing_alerts
    where parent_id = :'p1' and kind = 'double_subscription' and resolved_at is null),
  1, 'Deux contrats en vie préviennent l''équipe, une fois');
select pg_temp.lire(23, :'p1', 'sub_c', 'canceled', now() + interval '2 hours');
select is(
  (select stripe_subscription_id || ' ' || status from public.subscriptions where parent_id = :'p1'),
  'sub_b active', 'Le plus récent s''arrête : l''accès tient par l''autre');
select is(
  (select count(*)::int from public.billing_alerts where parent_id = :'p1' and resolved_at is null),
  0, 'Et l''alerte se ferme seule');

-- ========================================================= ce que l'écran lit
select pg_temp.lire(24, :'p1', 'sub_b', 'active', now() + interval '1 hour', '2027-03-01', null);
select pg_temp.agir(:'p1');
set local role authenticated;
select is(public.access_state() ->> 'status', 'active', 'Un contrat qui continue se dit actif');
select is(
  (public.access_state() ->> 'next_debit_at')::timestamptz, '2027-03-01'::timestamptz,
  'Le prochain prélèvement est annoncé');
select is(public.access_state() -> 'plan_name' ->> 'fr', 'Formule mensuelle', 'Avec le nom de la formule');
select is((public.access_state() ->> 'has_contract')::boolean, true, 'Et l''achat est fermé');
reset role;

select pg_temp.lire(25, :'p1', 'sub_b', 'active', now() + interval '1 hour', '2027-03-01', '2027-03-01');
set local role authenticated;
select is(public.access_state() ->> 'status', 'canceled', 'Une résiliation programmée se dit résiliée');
select is(
  (public.access_state() ->> 'current_period_end')::timestamptz, '2027-03-01'::timestamptz,
  'Avec sa date de fin');
select is(public.access_state() ->> 'next_debit_at', null, 'Et sans prélèvement à venir');
select is((public.access_state() ->> 'has_access')::boolean, true, 'L''accès, lui, reste ouvert');
select is((public.access_state() ->> 'has_contract')::boolean, true, 'Le contrat court encore : pas de second achat');
reset role;

select pg_temp.lire(26, :'p1', 'sub_b', 'past_due', now() + interval '1 hour');
set local role authenticated;
select is(
  public.access_state() ->> 'current_period_end', null,
  'Un paiement en retard n''annonce pas de renouvellement');
reset role;

-- ========================================================= ouvrir un paiement
create temp table verrou as select public.claim_checkout(:'p2') as pris;
select isnt((select pris ->> 'token' from verrou), null, 'Le premier clic prend le verrou');
select is(public.claim_checkout(:'p2'), null, 'Le second, simultané, ne l''a pas');
select is(
  public.attach_stripe_customer(:'p2', gen_random_uuid(), 'cus_autre'), false,
  'Sans le bon jeton, on n''attache aucun client');
select is(
  public.attach_stripe_customer(:'p2', (select (pris ->> 'token')::uuid from verrou), 'cus_2'), true,
  'Avec, si');
select is(
  public.finish_checkout(:'p2', (select (pris ->> 'token')::uuid from verrou)), true,
  'Le verrou se rend');
select is(public.claim_checkout(:'p2') ->> 'customer', 'cus_2', 'Et se reprend, avec le client connu');
update public.stripe_customers set checkout_until = now() - interval '1 second' where parent_id = :'p2';
select isnt(public.claim_checkout(:'p2'), null, 'Un verrou oublié expire seul');
select is(
  public.finish_checkout(:'p2', (select (pris ->> 'token')::uuid from verrou)), false,
  'Celui qui l''a perdu l''apprend');

-- ========================================================= supprimer un compte
select pg_temp.lire(30, :'p3', 'sub_3', 'active', now(), now() + interval '20 days', null, 'cus_3');
select pg_temp.agir(:'p3');
set local role authenticated;
select is(public.delete_account(:'p3', 'SUPPRIMER'), 'ok', 'Une application supprime le compte par la fonction SQL');
reset role;
select results_eq(
  $$select to_jsonb(c) - 'requested_at' - 'next_attempt_at' from public.stripe_cancellations as c$$,
  $$values ('{"stripe_customer_id": "cus_3", "attempts": 0, "last_error": null}'::jsonb)$$,
  'Il reste une résiliation à faire, et rien d''autre qu''un identifiant Stripe');

-- Un paiement ouvert avant la suppression, sans abonnement encore.
delete from auth.users where id = :'p2';
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_customer_id = 'cus_2'),
  1, 'Un paiement seulement ouvert laisse aussi sa demande, quel que soit le chemin');

select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 2, 'Le serveur prend ce qui attend');
select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 0, 'Une demande prise ne se prend pas deux fois');
update public.stripe_cancellations set next_attempt_at = now();
select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 2, 'Et revient si elle n''a pas abouti');

delete from public.stripe_cancellations;
select is(
  pg_temp.lire(40, :'p3', 'sub_tard', 'active', now(), now() + interval '20 days', null, 'cus_tard'),
  'no_parent', 'Un abonnement né après la suppression est reconnu');
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_customer_id = 'cus_tard'),
  1, 'Et mis en file de résiliation');

-- ========================================================= ce que l'équipe voit
select is(
  pg_temp.lire(41, null, 'sub_inconnu', 'active', now(), now(), null, 'cus_inconnu'),
  'unlinked', 'Un abonnement que rien ne rattache n''est pas résilié');
select pg_temp.agir(:'p4');
set local role authenticated;
select throws_ok('select public.billing_alerts_open()', 'OL033', null, 'Un parent ne lit pas les alertes');
reset role;
insert into public.staff_members (user_id, role) values (:'p4', 'admin');
set local role authenticated;
select ok(
  public.billing_alerts_open() @> '[{"kind": "unlinked_subscription", "reference": "sub_inconnu"}]'::jsonb,
  'L''administration, si');
reset role;

-- ========================================================= une famille remise à zéro
select pg_temp.lire(50, :'p4', 'sub_4', 'active', now(), now() + interval '20 days', null, 'cus_4');
delete from public.subscriptions where parent_id = :'p4';
delete from public.stripe_subscriptions where parent_id = :'p4';
select is(
  pg_temp.lire(51, :'p4', 'sub_4', 'canceled', now(), now() + interval '20 days', null, 'cus_4'),
  'ignored', 'La fin d''un contrat oublié ne revient pas sur un compte vidé');

select * from finish();
rollback;
