-- UN SEUL ABONNEMENT PAR FAMILLE, ET UNE RÉSILIATION QUI NE SE PERD PAS (ADR 0098).
--
-- `subscriptions` reste ce que lisent les trois clients : une ligne par parent. Elle
-- n'est plus écrite directement par le webhook. Chaque abonnement de Stripe a sa ligne
-- dans `stripe_subscriptions`, et la base en déduit celle qui compte.
--
-- Aucune ligne existante n'est effacée. Aucune de ces tables ne s'ouvre à un client.
--
-- `now()` n'apparaît ici que pour des durées TECHNIQUES : un verrou qui expire, un
-- nouvel essai. Aucun droit d'accès n'en dépend, et l'heure simulée d'un compte de test
-- ne doit pas les déplacer.

-- ------------------------------------------------------------ le client Stripe
-- Connu AVANT le paiement : c'est par lui qu'on retrouve chez Stripe les abonnements et
-- les sessions de paiement d'une famille.
create table public.stripe_customers (
  parent_id uuid primary key references public.parents (id) on delete cascade,
  stripe_customer_id text unique,
  -- Une seule ouverture de paiement à la fois. Le jeton dit qui la tient.
  checkout_token uuid,
  checkout_until timestamptz,
  created_at timestamptz not null default now()
);

comment on table public.stripe_customers is
  'Client Stripe d''un parent, et le verrou qui n''ouvre qu''un paiement à la fois. Serveur uniquement.';

-- ------------------------------------------------- un abonnement, une ligne
create table public.stripe_subscriptions (
  stripe_subscription_id text primary key,
  parent_id uuid not null references public.parents (id) on delete cascade,
  stripe_customer_id text,
  -- L'état écrit par Stripe, tel quel. L'énumération affichée s'en déduit.
  stripe_status text not null,
  price_lookup_key text,
  plan_code text,
  -- CE QUE CET ABONNÉ PAIE. Un abonné garde son prix quand la formule en change : le
  -- montant de la formule ne dirait donc pas la vérité à tous.
  amount_cents integer,
  currency text,
  billing_interval text,
  current_period_end timestamptz,
  cancel_at timestamptz,
  trial_end timestamptz,
  stripe_created_at timestamptz,
  -- Le ticket de la lecture qui a écrit cette ligne (voir `stripe_sync_ticket`).
  applied_ticket bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.stripe_subscriptions is
  'Chaque abonnement connu chez Stripe, tel que Stripe le décrit. Serveur uniquement : les clients lisent access_state.';

create index stripe_subscriptions_parent on public.stripe_subscriptions (parent_id);

create trigger stripe_subscriptions_set_updated_at
  before update on public.stripe_subscriptions
  for each row execute function public.set_updated_at();

alter table public.subscriptions
  add column stripe_status text,
  add column plan_code text,
  add column amount_cents integer,
  add column currency text,
  add column billing_interval text;

-- Le client Stripe d'une famille est celui de `stripe_customers`, unique. Ici, c'est celui
-- du contrat : posé par erreur sur le client d'une autre famille, il doit pouvoir s'écrire.
alter table public.subscriptions drop constraint subscriptions_stripe_customer_id_key;

comment on column public.subscriptions.amount_cents is
  'Ce que cet abonné paie, lu chez Stripe. Sert à l''afficher, jamais à facturer.';

-- --------------------------------------------- ce qu'une suppression laisse
-- ON NE RÉSILIE QUE CE QU'UNE SUPPRESSION A INSCRIT ICI. Un compte que cette base ne
-- connaît pas n'est pas un compte supprimé : il peut appartenir à une autre base, ou
-- manquer à une sauvegarde restaurée.
--
-- Une ligne par référence Stripe, et rien d'autre de la famille :
--   sub_…  ce contrat-là, connu de la base au moment de la suppression ;
--   cus_…  le client Stripe du compte effacé : ses paiements ouverts, et ce qui en naîtrait.
--
-- La ligne RESTE une fois la résiliation faite, 90 jours. Un événement de Stripe peut
-- arriver après : trois jours de rejeux automatiques, trente à la main, et trois
-- échéances mensuelles pour un contrat que tout le monde aurait manqué. Passé ce délai,
-- un contrat inconnu se signale au lieu de s'arrêter. Une demande non faite ne part pas.
create table public.stripe_cancellations (
  stripe_reference text primary key,
  deleted_at timestamptz not null default now(),
  requested_at timestamptz not null default now(),
  attempts integer not null default 0,
  next_attempt_at timestamptz not null default now(),
  last_error text,
  done_at timestamptz,
  constraint stripe_cancellations_reference check (stripe_reference ~ '^(sub|cus)_')
);

comment on table public.stripe_cancellations is
  'Contrats et clients Stripe d''un compte effacé : à résilier, puis gardés 90 jours pour reconnaître un événement tardif. Un identifiant Stripe, aucune autre donnée.';

-- ---------------------------------------------------------- alertes de l'équipe
create table public.billing_alerts (
  id uuid primary key default extensions.gen_random_uuid(),
  kind text not null,
  parent_id uuid references public.parents (id) on delete cascade,
  stripe_reference text not null,
  opened_at timestamptz not null default now(),
  resolved_at timestamptz,
  constraint billing_alerts_kind check (
    kind in ('double_subscription', 'unlinked_subscription', 'refund_due')
  )
);

comment on table public.billing_alerts is
  'Situations de paiement à regarder à la main. Lues par l''administration avec billing_alerts_open().';

create unique index billing_alerts_one_open
  on public.billing_alerts (kind, stripe_reference) where resolved_at is null;
create index billing_alerts_parent on public.billing_alerts (parent_id);

-- ------------------------------------------------------------------ fermetures
alter table public.stripe_customers enable row level security;
alter table public.stripe_subscriptions enable row level security;
alter table public.stripe_cancellations enable row level security;
alter table public.billing_alerts enable row level security;

revoke all on public.stripe_customers, public.stripe_subscriptions,
  public.stripe_cancellations, public.billing_alerts
  from public, anon, authenticated;

-- ----------------------------------------------------------- reprise existante
insert into public.stripe_customers (parent_id, stripe_customer_id)
select s.parent_id, s.stripe_customer_id
  from public.subscriptions as s
 where s.stripe_customer_id is not null;

insert into public.stripe_subscriptions (
  stripe_subscription_id, parent_id, stripe_customer_id, stripe_status,
  price_lookup_key, plan_code, current_period_end, cancel_at, trial_end, stripe_created_at
)
select s.stripe_subscription_id, s.parent_id, s.stripe_customer_id, s.status::text,
       s.price_lookup_key,
       (select p.code from public.plans as p where p.stripe_lookup_key = s.price_lookup_key),
       s.current_period_end, s.cancel_at, s.trial_end, s.created_at
  from public.subscriptions as s
 where s.stripe_subscription_id is not null;

update public.subscriptions as s
   set stripe_status = m.stripe_status, plan_code = m.plan_code
  from public.stripe_subscriptions as m
 where m.stripe_subscription_id = s.stripe_subscription_id;

-- =========================================================== l'ordre des lectures
-- LE TICKET SE PREND AVANT DE LIRE STRIPE, et l'écriture le présente. Une lecture dont
-- le ticket est plus ancien que celui déjà appliqué est refusée.
--
-- Pourquoi cela suffit, sans verrou tenu pendant l'appel à Stripe : tout changement
-- envoie un événement, et son traitement prend un ticket APRÈS le changement. Le plus
-- grand ticket appliqué a donc toujours lu l'état d'après le dernier changement.
create sequence public.stripe_sync_tickets;
revoke all on sequence public.stripe_sync_tickets from public, anon, authenticated;

create function public.stripe_sync_ticket()
returns bigint
language sql
volatile
security definer
set search_path = ''
as $fn$
  select nextval('public.stripe_sync_tickets'::regclass)
$fn$;

comment on function public.stripe_sync_ticket is
  'Ticket à prendre AVANT de lire un abonnement chez Stripe. Serveur uniquement.';

-- ---------------------------------------------- un contrat qui court encore ?
-- Tout ce que Stripe peut encore prélever, ou reprendre.
create function public.stripe_status_is_live(p_status text)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  select coalesce(p_status in ('active', 'trialing', 'past_due', 'unpaid', 'paused'), false)
$fn$;

-- L'ABONNEMENT QUI COMPTE, parmi tous ceux d'un parent : celui qui donne le plus de
-- droits, puis le plus récent. Un ancien contrat ne remplace donc jamais le courant, et
-- si deux vivent malgré tout, l'accès tient.
create function public.project_subscription(p_parent_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_row public.stripe_subscriptions;
  v_live integer;
  v_reference text;
begin
  select * into v_row
    from public.stripe_subscriptions
   where parent_id = p_parent_id
   order by case
              when stripe_status in ('active', 'trialing') then 0
              when stripe_status = 'past_due' then 1
              when stripe_status in ('unpaid', 'paused') then 2
              when stripe_status = 'canceled' then 3
              else 4
            end,
            stripe_created_at desc nulls last,
            stripe_subscription_id desc
   limit 1;

  if not found then
    return;
  end if;

  insert into public.subscriptions as s (
    parent_id, stripe_customer_id, stripe_subscription_id, status, stripe_status,
    price_lookup_key, plan_code, amount_cents, currency, billing_interval,
    current_period_end, cancel_at, trial_end
  ) values (
    p_parent_id, v_row.stripe_customer_id, v_row.stripe_subscription_id,
    case
      when v_row.stripe_status in ('active', 'trialing', 'past_due', 'canceled')
        then v_row.stripe_status::public.subscription_status
      when v_row.stripe_status = 'unpaid' then 'past_due'::public.subscription_status
      else 'incomplete'::public.subscription_status
    end,
    v_row.stripe_status, v_row.price_lookup_key, v_row.plan_code, v_row.amount_cents,
    v_row.currency, v_row.billing_interval, v_row.current_period_end, v_row.cancel_at,
    v_row.trial_end
  )
  on conflict (parent_id) do update
    set stripe_customer_id = excluded.stripe_customer_id,
        stripe_subscription_id = excluded.stripe_subscription_id,
        status = excluded.status,
        stripe_status = excluded.stripe_status,
        price_lookup_key = excluded.price_lookup_key,
        plan_code = excluded.plan_code,
        amount_cents = excluded.amount_cents,
        currency = excluded.currency,
        billing_interval = excluded.billing_interval,
        current_period_end = excluded.current_period_end,
        cancel_at = excluded.cancel_at,
        trial_end = excluded.trial_end;

  -- Deux contrats en vie : l'équipe est prévenue, et l'alerte se ferme d'elle-même.
  select count(*) into v_live
    from public.stripe_subscriptions
   where parent_id = p_parent_id and public.stripe_status_is_live(stripe_status);

  if v_live > 1 then
    v_reference := coalesce(v_row.stripe_customer_id, v_row.stripe_subscription_id);
    insert into public.billing_alerts (kind, parent_id, stripe_reference)
    select 'double_subscription', p_parent_id, v_reference
     where not exists (
       select 1 from public.billing_alerts
        where kind = 'double_subscription' and parent_id = p_parent_id and resolved_at is null
     )
    on conflict do nothing;
  else
    update public.billing_alerts set resolved_at = now()
     where kind = 'double_subscription' and parent_id = p_parent_id and resolved_at is null;
  end if;
end;
$fn$;

comment on function public.project_subscription is
  'Écrit dans subscriptions l''abonnement qui compte pour ce parent, et signale deux contrats en vie. INTERNE.';

/**
 * ÉCRIRE CE QU'ON VIENT DE LIRE CHEZ STRIPE.
 *
 * Rend :
 *   applied    la lecture est écrite ;
 *   stale      une lecture plus récente l'était déjà ;
 *   deleted    une suppression faite ICI a inscrit ce contrat, ou son client. S'il vit
 *              encore, sa résiliation est demandée ;
 *   unlinked   aucun compte connu, et aucune suppression inscrite. Dans le doute, rien
 *              n'est résilié : l'équipe est prévenue.
 */
create function public.apply_stripe_subscription(
  p_ticket bigint,
  p_parent_id uuid,
  p_subscription jsonb
)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_id text := p_subscription ->> 'id';
  v_customer text := p_subscription ->> 'customer';
  v_status text := p_subscription ->> 'status';
  v_parent_id uuid;
  v_alive boolean;
  v_live boolean;
  v_deleted_at timestamptz;
  v_written integer;
begin
  if p_ticket is null or v_id is null or v_status is null then
    raise exception 'Lecture Stripe incomplète.' using errcode = 'check_violation';
  end if;

  -- Un abonnement déjà connu garde son compte. Sinon, celui que nomme l'appel, puis
  -- celui du client Stripe.
  select parent_id into v_parent_id
    from public.stripe_subscriptions where stripe_subscription_id = v_id;
  v_parent_id := coalesce(
    v_parent_id,
    p_parent_id,
    (select c.parent_id from public.stripe_customers as c where c.stripe_customer_id = v_customer)
  );

  -- Une écriture à la fois par famille. Une suppression en cours est attendue : soit le
  -- compte est encore là, soit il ne l'est plus, jamais entre les deux.
  perform 1 from public.parents where id = v_parent_id for no key update;
  v_alive := found;
  v_live := public.stripe_status_is_live(v_status);

  -- Inscrit par une suppression ? Le contrat d'abord. Le client ne suffit que si aucune
  -- famille d'ici ne porte le contrat : un client peut avoir reçu celui d'une autre.
  select d.deleted_at into v_deleted_at
    from public.stripe_cancellations as d
   where d.stripe_reference = v_id
      or (not v_alive and d.stripe_reference = v_customer)
   order by d.stripe_reference = v_id desc
   limit 1;

  if v_deleted_at is not null then
    -- Payé une fois le compte effacé : arrêter ne suffit pas, l'argent est à rendre. C'est
    -- la date de la FACTURE RÉGLÉE qui le dit, jamais l'état ni l'âge du contrat. Stripe
    -- compte en secondes entières. Une alerte par facture, même une fois traitée.
    insert into public.billing_alerts (kind, stripe_reference)
    select 'refund_due', i.invoice ->> 'id'
      from jsonb_array_elements(coalesce(p_subscription -> 'paid', '[]'::jsonb)) as i (invoice)
     where (i.invoice ->> 'at')::timestamptz >= date_trunc('second', v_deleted_at)
       and not exists (
         select 1 from public.billing_alerts as a
          where a.kind = 'refund_due' and a.stripe_reference = i.invoice ->> 'id'
       )
    on conflict do nothing;

    if v_live or v_status = 'incomplete' then
      insert into public.stripe_cancellations as d (stripe_reference, deleted_at)
      values (v_id, v_deleted_at)
      on conflict (stripe_reference) do update
        set requested_at = now(), next_attempt_at = now(), attempts = 0, done_at = null
        where d.done_at is not null;
    end if;
    return 'deleted';
  end if;

  if not v_alive then
    if v_live then
      insert into public.billing_alerts (kind, stripe_reference)
      values ('unlinked_subscription', v_id)
      on conflict do nothing;
    else
      update public.billing_alerts set resolved_at = now()
       where kind = 'unlinked_subscription' and stripe_reference = v_id and resolved_at is null;
    end if;
    return 'unlinked';
  end if;

  insert into public.stripe_subscriptions as s (
    stripe_subscription_id, parent_id, stripe_customer_id, stripe_status,
    price_lookup_key, plan_code, amount_cents, currency, billing_interval,
    current_period_end, cancel_at, trial_end, stripe_created_at, applied_ticket
  ) values (
    v_id, v_parent_id, v_customer, v_status,
    p_subscription ->> 'price_lookup_key',
    p_subscription ->> 'plan_code',
    (p_subscription ->> 'amount_cents')::integer,
    upper(p_subscription ->> 'currency'),
    p_subscription ->> 'billing_interval',
    (p_subscription ->> 'current_period_end')::timestamptz,
    (p_subscription ->> 'cancel_at')::timestamptz,
    (p_subscription ->> 'trial_end')::timestamptz,
    (p_subscription ->> 'created')::timestamptz,
    p_ticket
  )
  on conflict (stripe_subscription_id) do update
    set stripe_customer_id = excluded.stripe_customer_id,
        stripe_status = excluded.stripe_status,
        -- Un prix remplacé perd sa clé chez Stripe : l'abonné garde celle qu'on
        -- lui connaissait.
        price_lookup_key = coalesce(excluded.price_lookup_key, s.price_lookup_key),
        plan_code = coalesce(excluded.plan_code, s.plan_code),
        amount_cents = excluded.amount_cents,
        currency = excluded.currency,
        billing_interval = excluded.billing_interval,
        current_period_end = excluded.current_period_end,
        cancel_at = excluded.cancel_at,
        trial_end = excluded.trial_end,
        stripe_created_at = excluded.stripe_created_at,
        applied_ticket = excluded.applied_ticket
    where s.applied_ticket < excluded.applied_ticket;
  get diagnostics v_written = row_count;

  if v_written = 0 then
    return 'stale';
  end if;

  perform public.project_subscription(v_parent_id);
  return 'applied';
end;
$fn$;

comment on function public.apply_stripe_subscription is
  'Écrit un abonnement lu chez Stripe, si aucune lecture plus récente ne l''a été. Serveur uniquement.';

-- =========================================================== ouvrir un paiement
-- UNE OUVERTURE À LA FOIS PAR FAMILLE. Le verrou vit en base : deux onglets, ou deux
-- serveurs, voient le même. Il expire seul, pour qu'un serveur arrêté en route ne ferme
-- pas l'achat.
create function public.claim_checkout(p_parent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_token uuid;
  v_customer text;
begin
  insert into public.stripe_customers (parent_id) values (p_parent_id)
  on conflict (parent_id) do nothing;

  update public.stripe_customers
     set checkout_token = extensions.gen_random_uuid(),
         checkout_until = now() + interval '2 minutes'
   where parent_id = p_parent_id
     and (checkout_until is null or checkout_until <= now())
  returning checkout_token, stripe_customer_id into v_token, v_customer;

  if v_token is null then
    return null;
  end if;

  return jsonb_build_object(
    'token', v_token,
    'customer', v_customer,
    -- Un contrat ancien peut être attaché à un autre client Stripe. On rend le CONTRAT :
    -- cet autre client peut être celui d'une autre famille.
    'contracts', coalesce(
      (select jsonb_agg(s.stripe_subscription_id)
         from public.stripe_subscriptions as s
        where s.parent_id = p_parent_id
          and s.stripe_customer_id is distinct from v_customer),
      '[]'::jsonb
    )
  );
end;
$fn$;

comment on function public.claim_checkout is
  'Prend le verrou d''ouverture d''un paiement pour deux minutes. NULL : un autre le tient. Serveur uniquement.';

create function public.attach_stripe_customer(p_parent_id uuid, p_token uuid, p_customer text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  update public.stripe_customers
     set stripe_customer_id = p_customer
   where parent_id = p_parent_id and checkout_token = p_token;
  return found;
end;
$fn$;

comment on function public.attach_stripe_customer is
  'Note le client Stripe d''un parent. Faux si le verrou est perdu ou le compte effacé. Serveur uniquement.';

create function public.finish_checkout(p_parent_id uuid, p_token uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  update public.stripe_customers
     set checkout_token = null, checkout_until = null
   where parent_id = p_parent_id and checkout_token = p_token;
  return found;
end;
$fn$;

comment on function public.finish_checkout is
  'Rend le verrou. Faux si un autre l''a repris ou si le compte est effacé : la session ouverte doit alors être fermée. Serveur uniquement.';

-- =========================================================== résilier sans oublier
-- QUEL QUE SOIT LE CHEMIN DE LA SUPPRESSION (site, iPhone, Android, administration), la
-- cascade passe par ces deux tables. La demande s'écrit dans la même transaction : soit
-- le compte part et la demande reste, soit rien n'a eu lieu.
create function public.request_stripe_cancellation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_reference text := case tg_table_name
    when 'stripe_subscriptions' then to_jsonb(old) ->> 'stripe_subscription_id'
    else to_jsonb(old) ->> 'stripe_customer_id'
  end;
begin
  if v_reference is not null then
    insert into public.stripe_cancellations (stripe_reference)
    values (v_reference)
    on conflict (stripe_reference) do update
      set requested_at = now(), next_attempt_at = now(), attempts = 0, done_at = null;
  end if;
  return null;
end;
$fn$;

create trigger stripe_customers_request_cancellation
  after delete on public.stripe_customers
  for each row execute function public.request_stripe_cancellation();

create trigger stripe_subscriptions_request_cancellation
  after delete on public.stripe_subscriptions
  for each row execute function public.request_stripe_cancellation();

-- Prendre une demande la repousse : si le serveur s'arrête en route, elle revient
-- seule, de plus en plus espacée.
create function public.claim_stripe_cancellations(p_limit integer default 10)
returns setof text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
begin
  delete from public.stripe_cancellations where done_at < now() - interval '90 days';
  delete from public.billing_alerts
   where kind = 'refund_due' and resolved_at < now() - interval '90 days';

  return query
  update public.stripe_cancellations as c
     set attempts = c.attempts + 1,
         next_attempt_at = now() + least(
           interval '5 minutes' * power(2, least(c.attempts, 10)), interval '6 hours'
         )
   where c.stripe_reference in (
     select d.stripe_reference
       from public.stripe_cancellations as d
      where d.done_at is null and d.next_attempt_at <= now()
      order by d.next_attempt_at
      limit greatest(1, least(coalesce(p_limit, 10), 100))
      for update skip locked
   )
  returning c.stripe_reference;
end;
$fn$;

comment on function public.claim_stripe_cancellations is
  'Les références Stripe à résilier maintenant. Chaque prise programme le prochain essai ; les traces de plus de 90 jours partent. Serveur uniquement.';

create function public.finish_stripe_cancellation(p_reference text, p_error text default null)
returns void
language sql
volatile
security definer
set search_path = ''
as $fn$
  update public.stripe_cancellations
     set done_at = case when p_error is null then now() end,
         last_error = p_error
   where stripe_reference = p_reference
$fn$;

comment on function public.finish_stripe_cancellation is
  'Résiliation faite, ou la raison de l''échec. Serveur uniquement.';

-- --------------------------------------------- ce que l'administration regarde
-- Des identifiants Stripe, et rien d'une famille : lire un dossier passe par
-- `find_family` (ADR 0097).
create function public.billing_alerts_open()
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

  return coalesce((
    select jsonb_agg(
             jsonb_build_object(
               'id', a.id, 'kind', a.kind, 'reference', a.reference, 'since', a.since
             )
             order by a.since
           )
      from (
        select id, kind, stripe_reference as reference, opened_at as since
          from public.billing_alerts where resolved_at is null
        union all
        -- Deux essais manqués, ou trois heures sans que personne ne l'ait prise : la
        -- tâche planifiée ne tourne pas. Sans identifiant : elle se ferme une fois faite.
        select null, 'cancellation_pending', stripe_reference, requested_at
          from public.stripe_cancellations
         where done_at is null
           and (attempts >= 2 or requested_at < now() - interval '3 hours')
      ) as a
  ), '[]'::jsonb);
end;
$fn$;

comment on function public.billing_alerts_open is
  'Paiements à vérifier à la main : deux contrats, contrat sans compte, paiement à rembourser, résiliation qui n''aboutit pas. Administrateur seul.';

-- Un remboursement se fait à la main, chez Stripe : quelqu'un doit pouvoir dire « fait ».
create function public.close_billing_alert(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_kind text;
  v_reference text;
begin
  if not public.is_staff(array['admin']::public.staff_role[]) then
    raise exception 'Réservé à l''administration.' using errcode = 'OL033';
  end if;

  update public.billing_alerts set resolved_at = now()
   where id = p_id and resolved_at is null
  returning kind, stripe_reference into v_kind, v_reference;

  if found then
    perform public.record_audit(
      'billing_alert_closed', 'billing_alert', v_reference, jsonb_build_object('kind', v_kind)
    );
  end if;
end;
$fn$;

comment on function public.close_billing_alert is
  'Ferme une alerte de paiement traitée à la main, et l''inscrit au journal. Administrateur seul.';

-- ----------------------------------------- une famille de test remise à zéro
-- Seul ajout : l'abonnement s'efface aussi de ce que nous savons de Stripe.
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
  -- Et chez Stripe : ces deux suppressions y demandent la résiliation.
  delete from public.stripe_subscriptions where parent_id = p_parent_id;
  delete from public.stripe_customers where parent_id = p_parent_id;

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

-- ------------------------------------------------------------------ exécution
revoke execute on function
  public.stripe_sync_ticket(),
  public.stripe_status_is_live(text),
  public.project_subscription(uuid),
  public.apply_stripe_subscription(bigint, uuid, jsonb),
  public.claim_checkout(uuid),
  public.attach_stripe_customer(uuid, uuid, text),
  public.finish_checkout(uuid, uuid),
  public.request_stripe_cancellation(),
  public.claim_stripe_cancellations(integer),
  public.finish_stripe_cancellation(text, text),
  public.billing_alerts_open(),
  public.close_billing_alert(uuid)
  from public, anon, authenticated;

grant execute on function
  public.stripe_sync_ticket(),
  public.apply_stripe_subscription(bigint, uuid, jsonb),
  public.claim_checkout(uuid),
  public.attach_stripe_customer(uuid, uuid, text),
  public.finish_checkout(uuid, uuid),
  public.claim_stripe_cancellations(integer),
  public.finish_stripe_cancellation(text, text)
  to service_role;

grant execute on function public.billing_alerts_open(), public.close_billing_alert(uuid)
  to authenticated;

-- =========================================================== ce que lit l'écran
-- CE QUE LES TROIS CLIENTS MONTRENT, CALCULÉ ICI.
--
-- Une résiliation programmée se montre comme une résiliation : statut `canceled`, et la
-- date de fin. Les applications déjà installées savent dire « Accès ouvert jusqu'au … »
-- pour ce statut : elles disent donc vrai sans mise à jour. Le droit d'accès, lui, reste
-- `has_access`.
--
-- La date de période n'est rendue que lorsqu'elle est vraie à afficher : un paiement
-- refusé n'a pas de « prochain renouvellement ».
create or replace function public.access_state(p_parent_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid := coalesce(p_parent_id, auth.uid());
  v_created timestamptz;
  v_trial_days integer := public.app_setting_int('subscription_trial_days', 7);
  v_row public.subscriptions;
  v_running boolean;
  v_ending boolean;
begin
  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Compte inconnu ou hors de cette session.' using errcode = 'OL010';
  end if;

  select created_at into v_created from public.parents where id = v_parent_id;
  select * into v_row from public.subscriptions where parent_id = v_parent_id;

  v_running := coalesce(v_row.status in ('active', 'trialing'), false);
  v_ending := v_running and v_row.cancel_at is not null;

  return jsonb_build_object(
    'has_access', public.has_active_access(v_parent_id),
    'status', case when v_ending then 'canceled' else coalesce(v_row.status::text, 'none') end,
    'child_count', coalesce(v_row.child_count, 0),
    'current_period_end', case
      when v_ending then v_row.cancel_at
      when v_running or v_row.status = 'canceled' then v_row.current_period_end
      else null
    end,
    'cancel_at', v_row.cancel_at,
    'price_lookup_key', v_row.price_lookup_key,
    -- La formule de l'abonné, même retirée de la vente depuis.
    'plan_name', (select p.name from public.plans as p where p.code = v_row.plan_code),
    'amount_cents', v_row.amount_cents,
    'currency', v_row.currency,
    'billing_interval', v_row.billing_interval,
    'next_debit_at', case
      when v_running and (v_row.cancel_at is null or v_row.cancel_at > v_row.current_period_end)
        then v_row.current_period_end
      else null
    end,
    -- Un contrat que Stripe peut encore prélever. Tant qu'il y en a un, on n'en vend
    -- pas un second.
    'has_contract',
      v_running or coalesce(v_row.status = 'past_due', false)
      or exists (
        select 1 from public.stripe_subscriptions as s
         where s.parent_id = v_parent_id and public.stripe_status_is_live(s.stripe_status)
      ),
    -- Fin de l'essai, pour l'afficher sans la recalculer côté client.
    'trial_ends_at',
      case
        when v_row.parent_id is not null then null
        when v_trial_days > 0 and v_created is not null
          then v_created + make_interval(days => v_trial_days)
        else null
      end,
    'expiry_behavior', public.app_setting_text('subscription_expiry_behavior', 'read_only'),
    'max_children', public.app_setting_int('max_children_per_account', 2)
  );
end;
$fn$;

comment on function public.access_state is
  'Droit d''accès et de quoi l''expliquer : statut à afficher, formule, prix payé, prochain prélèvement ou fin réelle, fin d''essai, nombre d''enfants inclus.';

revoke execute on function public.access_state(uuid) from public, anon, authenticated;
grant execute on function public.access_state(uuid) to authenticated;

comment on column public.plans.trial_days is
  'N''est plus appliqué. Le seul essai gratuit est celui du compte, subscription_trial_days (ADR 0098).';
