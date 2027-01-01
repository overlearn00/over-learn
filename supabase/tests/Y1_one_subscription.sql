-- Un seul abonnement par famille, et une résiliation qui ne se perd pas (ADR 0098).
--
-- Chaque règle se joue contre la base : l'ordre des lectures, l'abonnement qui compte,
-- le verrou d'ouverture, et la demande laissée par une suppression.
begin;
create extension if not exists pgtap with schema extensions;

select plan(71);

-- ------------------------------------------------------------- décor
-- Ce que d'autres tests ont laissé ne compte pas ici.
delete from public.stripe_cancellations;
delete from public.billing_alerts;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', ('00000000-0000-4000-8000-0000000f100' || n)::uuid,
       'authenticated', 'authenticated', 'contrat.' || n || '@overlearn.test', '', now(), now()
  from generate_series(1, 6) as n;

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
  p_cancel timestamptz default null, p_customer text default 'cus_1', p_paid jsonb default '[]'
) returns text language sql as $$
  select public.apply_stripe_subscription(p_ticket, p_parent::uuid, jsonb_build_object(
    'id', p_id, 'customer', p_customer, 'status', p_status, 'created', p_created,
    'price_lookup_key', 'overlearn_famille_mensuel', 'plan_code', 'famille-mensuel',
    'amount_cents', 790, 'currency', 'eur', 'billing_interval', 'month',
    'current_period_end', p_end, 'cancel_at', p_cancel, 'trial_end', null, 'paid', p_paid));
$$;

\set p1 '00000000-0000-4000-8000-0000000f1001'
\set p2 '00000000-0000-4000-8000-0000000f1002'
\set p3 '00000000-0000-4000-8000-0000000f1003'
\set p4 '00000000-0000-4000-8000-0000000f1004'
\set p5 '00000000-0000-4000-8000-0000000f1005'
\set p6 '00000000-0000-4000-8000-0000000f1006'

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
            'claim_stripe_cancellations(integer)', 'finish_stripe_cancellation(text, text)', 'request_stripe_cancellation()',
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
  $$select to_jsonb(c) - 'deleted_at' - 'requested_at' - 'next_attempt_at'
      from public.stripe_cancellations as c$$,
  $$values ('{"stripe_reference": "sub_3", "attempts": 0, "last_error": null, "done_at": null}'::jsonb)$$,
  'Il reste ce contrat précis à résilier, et rien d''autre qu''un identifiant Stripe');

-- Un paiement ouvert avant la suppression, sans abonnement encore.
delete from auth.users where id = :'p2';
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference = 'cus_2'),
  1, 'Un paiement seulement ouvert laisse son client, quel que soit le chemin');

select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 2, 'Le serveur prend ce qui attend');
select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 0, 'Une demande prise ne se prend pas deux fois');
update public.stripe_cancellations set next_attempt_at = now();
select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 2, 'Et revient si elle n''a pas abouti');

-- Faite, la demande devient une trace : elle ne revient pas, et part après 90 jours.
select public.finish_stripe_cancellation('sub_3');
select public.finish_stripe_cancellation('cus_2');
update public.stripe_cancellations set next_attempt_at = now();
select is(
  (select count(*)::int from public.claim_stripe_cancellations(10)), 0, 'Une demande faite ne revient pas');
select is(
  (select count(*)::int from public.stripe_cancellations where done_at is not null), 2, 'Sa trace reste');

-- ------------------------------------------------ un contrat né après la suppression
-- Une facture réglée, comme le serveur la présente.
create function pg_temp.regle(p_id text, p_at timestamptz) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('id', p_id, 'at', p_at));
$$;

select is(
  pg_temp.lire(40, :'p2', 'sub_tard', 'incomplete', now(), now() + interval '20 days', null, 'cus_2'),
  'deleted', 'Un contrat né sur le client d''un compte effacé ici est reconnu');
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference = 'sub_tard' and done_at is null),
  1, 'Et sa résiliation demandée');
select is(
  (select count(*)::int from public.billing_alerts where kind = 'refund_due'), 0,
  'Rien de payé : rien à rendre');
select pg_temp.lire(41, :'p2', 'sub_tard', 'active', now(), now() + interval '20 days', null, 'cus_2',
                    pg_temp.regle('in_tard', now() + interval '1 second'));
select is(
  (select count(*)::int from public.billing_alerts where stripe_reference = 'in_tard' and kind = 'refund_due'),
  1, 'Payé ensuite : la somme est à rendre, même si le contrat était déjà inscrit');
update public.billing_alerts set resolved_at = now() where stripe_reference = 'in_tard';
select pg_temp.lire(42, :'p2', 'sub_tard', 'canceled', now(), now() + interval '20 days', null, 'cus_2',
                    pg_temp.regle('in_tard', now() + interval '1 second'));
select is(
  (select count(*)::int from public.billing_alerts where stripe_reference = 'in_tard'),
  1, 'Un événement rejoué ne redemande pas un remboursement déjà traité');
select is(
  pg_temp.lire(43, :'p2', 'sub_avant', 'active', now() - interval '3 days', now() + interval '20 days', null, 'cus_2',
               pg_temp.regle('in_avant', now() - interval '3 days')),
  'deleted', 'Un contrat plus ancien que la suppression s''arrête aussi');
select is(
  (select count(*)::int from public.billing_alerts where stripe_reference = 'in_avant'),
  0, 'Payé avant la suppression : rien à rembourser');
select pg_temp.lire(44, :'p2', 'sub_avant', 'canceled', now() - interval '3 days', now() + interval '50 days', null, 'cus_2',
                    pg_temp.regle('in_renouvele', now() + interval '1 second'));
select is(
  (select count(*)::int from public.billing_alerts where stripe_reference = 'in_renouvele'),
  1, 'Renouvelé après : à rendre, même contrat ancien et déjà arrêté');

-- Le contrat d'une famille d'ici, posé sur le client du compte effacé, n'est pas le sien.
select is(
  pg_temp.lire(45, :'p5', 'sub_voisin', 'active', now(), now() + interval '20 days', null, 'cus_2'),
  'applied', 'Le contrat d''une famille vivante reste à elle');
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference = 'sub_voisin'),
  0, 'Et ne s''arrête pas');
delete from public.stripe_subscriptions where stripe_subscription_id = 'sub_voisin';

-- ------------------------------------------------ dans le doute, rien ne s'arrête
select is(
  pg_temp.lire(44, '00000000-0000-4000-8000-0000000f1099', 'sub_ailleurs', 'active', now(), now(), null, 'cus_ailleurs'),
  'unlinked', 'Un compte que cette base ne connaît pas n''est pas un compte supprimé');
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference in ('sub_ailleurs', 'cus_ailleurs')),
  0, 'Rien n''est résilié');
select is(
  (select count(*)::int from public.billing_alerts
    where stripe_reference = 'sub_ailleurs' and kind = 'unlinked_subscription' and resolved_at is null),
  1, 'L''équipe est prévenue');

-- Une trace plus vieille que 90 jours ne suffit plus à arrêter un contrat.
update public.stripe_cancellations set done_at = now() - interval '91 days' where stripe_reference = 'cus_2';
update public.stripe_cancellations set done_at = null, next_attempt_at = now() + interval '1 day',
       requested_at = now() - interval '200 days'
 where stripe_reference = 'sub_3';
select public.claim_stripe_cancellations(1);
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference = 'cus_2'),
  0, 'La trace d''une demande faite part après 90 jours');
select is(
  (select count(*)::int from public.stripe_cancellations where stripe_reference = 'sub_3'),
  1, 'Une demande qui attend encore, jamais');

-- ------------------------------------------ un contrat égaré chez une autre famille
select public.claim_checkout(:'p5') ->> 'token' as jeton \gset
select public.attach_stripe_customer(:'p5', :'jeton', 'cus_5');
select pg_temp.lire(60, :'p5', 'sub_5', 'active', now(), now() + interval '20 days', null, 'cus_5');
select is(
  pg_temp.lire(61, :'p6', 'sub_6', 'active', now(), now() + interval '20 days', null, 'cus_5'),
  'applied', 'Un contrat posé sur le client d''une autre famille s''écrit sur son compte');
select is(
  public.claim_checkout(:'p6') -> 'contracts', '["sub_6"]'::jsonb,
  'À l''achat, on relit ce contrat, pas le client de l''autre');
delete from auth.users where id = :'p6';
select results_eq(
  $$select stripe_reference from public.stripe_cancellations where stripe_reference in ('sub_6', 'sub_5', 'cus_5')$$,
  $$values ('sub_6')$$, 'Son compte supprimé, lui seul s''arrête');
select is(
  pg_temp.lire(62, :'p5', 'sub_5', 'active', now(), now() + interval '20 days', null, 'cus_5'),
  'applied', 'L''autre famille garde le sien');

-- ------------------------------------- terminé avant d'être connu : l'ordre tient aussi
select pg_temp.lire(71, :'p4', 'sub_main', 'canceled', now(), now(), null, 'cus_main');
select is(
  pg_temp.lire(70, :'p4', 'sub_main', 'active', now(), now(), null, 'cus_main'),
  'stale', 'Un contrat jamais vu, lu terminé, ne redevient pas actif par une lecture plus ancienne');

-- ========================================================= ce que l'équipe voit
select is(
  pg_temp.lire(80, null, 'sub_inconnu', 'active', now(), now(), null, 'cus_inconnu'),
  'unlinked', 'Un abonnement que rien ne rattache n''est pas résilié');
delete from public.stripe_cancellations;
insert into public.stripe_cancellations (stripe_reference, requested_at) values
  ('sub_frais', now() - interval '1 hour'), ('sub_oublie', now() - interval '4 hours');
insert into public.stripe_cancellations (stripe_reference, requested_at, done_at) values
  ('sub_fait', now() - interval '4 hours', now());
select id as alerte from public.billing_alerts where stripe_reference = 'sub_inconnu' \gset

select pg_temp.agir(:'p4');
set local role authenticated;
select throws_ok('select public.billing_alerts_open()', 'OL033', null, 'Un parent ne lit pas les alertes');
select throws_ok(
  format('select public.close_billing_alert(%L)', :'alerte'), 'OL033', null, 'Ni n''en ferme');
reset role;
insert into public.staff_members (user_id, role) values (:'p4', 'admin');
set local role authenticated;
select ok(
  public.billing_alerts_open() @> '[{"kind": "unlinked_subscription", "reference": "sub_inconnu"}]'::jsonb,
  'L''administration, si');
select is(
  (select jsonb_agg(a ->> 'reference') from jsonb_array_elements(public.billing_alerts_open()) as a
    where a ->> 'kind' = 'cancellation_pending'),
  '["sub_oublie"]'::jsonb, 'Une résiliation qui attend depuis plus de trois heures se voit, même jamais essayée');
select public.close_billing_alert(:'alerte');
select ok(
  not public.billing_alerts_open() @> '[{"reference": "sub_inconnu"}]'::jsonb, 'Une alerte traitée se ferme');
reset role;
select is(
  (select entity_id from public.admin_audit_log where action = 'billing_alert_closed' and actor_id = :'p4'),
  'sub_inconnu', 'Et le journal le garde');

-- ========================================================= une famille remise à zéro
select pg_temp.lire(90, :'p4', 'sub_4', 'active', now(), now() + interval '20 days', null, 'cus_4');
delete from public.subscriptions where parent_id = :'p4';
delete from public.stripe_subscriptions where parent_id = :'p4';
select is(
  pg_temp.lire(91, :'p4', 'sub_4', 'canceled', now(), now() + interval '20 days', null, 'cus_4'),
  'deleted', 'La fin d''un contrat oublié est reconnue');
select is(
  (select count(*)::int from public.subscriptions where parent_id = :'p4'),
  0, 'Et ne revient pas sur un compte vidé');

select * from finish();
rollback;
