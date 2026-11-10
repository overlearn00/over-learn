-- ============================================================================
-- LES FORMULES D'ABONNEMENT — le prix sort du code et des réglages, et entre
-- dans une table qu'Aïda pilote depuis l'administration.
--
-- Jusqu'ici, le tarif annoncé vivait dans deux réglages
-- (`public_price_month_cents`, `public_price_currency`) et la clé du prix
-- Stripe dans un troisième (`subscription_price_lookup_key`). Un seul montant,
-- un seul plan, rien pour décrire ce que la formule contient, rien pour en
-- proposer une deuxième, et un montant affiché qui pouvait diverger du montant
-- prélevé sans que personne ne le voie.
--
-- CE QUE CETTE TABLE NE FAIT PAS, ET C'EST VOLONTAIRE.
-- Elle ne décide d'AUCUN droit d'accès. L'essai gratuit (`subscription_trial_days`)
-- et le nombre d'enfants couverts (`subscription_tier_child_count`) restent des
-- réglages lus par `access_state`. Brancher l'accès sur `plans` changerait ce
-- que des familles déjà abonnées peuvent faire, et cela ne se décide pas dans
-- la même livraison que l'écran qui affiche les prix. `trial_days` ici est
-- l'essai que STRIPE accorde à l'abonnement payant, pas l'essai gratuit du
-- produit.
--
-- QUI ÉCRIT. Les administrateurs seulement, par la RLS. Chaque création et
-- modification est inscrite au journal d'audit par un trigger : un prix qui
-- change sans trace est exactement ce qu'un journal doit montrer.
--
-- CE QUI NE S'ÉCRIT JAMAIS (audit de la PR 21) :
--   * une formule ne se SUPPRIME pas, par aucun client : elle se retire de la
--     vente. Supprimée, elle laisserait chez Stripe un prix actif et des
--     abonnés rattachés à une formule qui n'existe plus ;
--   * sa clé de prix Stripe ne CHANGE plus une fois un prix créé : l'ancien
--     prix resterait actif chez Stripe sous l'ancienne clé, et le paiement en
--     chercherait un autre.
--
-- STRIPE. Les prix Stripe sont IMMUABLES : un montant ne se modifie pas, on en
-- crée un nouveau. La synchronisation est faite côté serveur, par l'action
-- d'enregistrement de l'administration (jamais par le navigateur), retrouve le
-- prix par `stripe_lookup_key`, en crée un nouveau quand le montant change et
-- archive l'ancien. `stripe_price_id` garde le prix COURANT, pour le journal et
-- pour l'écran ; le paiement, lui, retrouve toujours le prix par sa clé.
-- ============================================================================

create type public.billing_interval as enum ('month', 'year');

create table public.plans (
  id uuid primary key default extensions.gen_random_uuid(),
  -- Un code stable, qui ne change pas quand le nom commercial change.
  code text not null unique,
  -- Champs traduisibles : JSONB par langue, `fr` obligatoire.
  name jsonb not null,
  -- Ce que la formule contient : une LISTE de lignes par langue.
  features jsonb not null default '{"fr": []}'::jsonb,
  -- NULL tant que le montant n'est pas décidé. Une formule sans montant ne
  -- peut pas être active (contrainte plus bas) : un prix « à confirmer » ne
  -- s'affiche jamais à une famille.
  amount_cents integer,
  currency text not null default 'EUR',
  billing_interval public.billing_interval not null default 'month',
  trial_days integer not null default 0,
  is_active boolean not null default false,
  sort_order integer not null default 0,
  stripe_lookup_key text unique,
  stripe_price_id text,
  -- Formule de démonstration : son montant n'a pas été confirmé, et le site le
  -- dit (« tarif provisoire »).
  is_demo boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint plans_code_format check (code ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint plans_name_fr check (
    jsonb_typeof(name) = 'object' and length(btrim(coalesce(name ->> 'fr', ''))) > 0
  ),
  constraint plans_features_shape check (
    jsonb_typeof(features) = 'object'
    and features ? 'fr'
    and jsonb_typeof(features -> 'fr') = 'array'
  ),
  constraint plans_amount_positive check (amount_cents is null or amount_cents >= 0),
  constraint plans_active_has_amount check (not is_active or amount_cents is not null),
  constraint plans_currency_format check (currency ~ '^[A-Z]{3}$'),
  constraint plans_trial_sane check (trial_days between 0 and 90),
  constraint plans_lookup_key_format check (
    stripe_lookup_key is null or stripe_lookup_key ~ '^[a-z0-9_]{3,64}$'
  )
);

comment on table public.plans is
  'Formules d''abonnement affichées et vendues. N''applique aucun droit d''accès : voir access_state.';
comment on column public.plans.amount_cents is
  'Montant en centimes. NULL tant qu''il n''est pas décidé ; une formule sans montant ne peut pas être active.';
comment on column public.plans.trial_days is
  'Essai accordé par Stripe à l''abonnement payant. L''essai gratuit du produit reste le réglage subscription_trial_days.';
comment on column public.plans.stripe_price_id is
  'Prix Stripe courant, posé par la synchronisation côté serveur. Le paiement retrouve le prix par stripe_lookup_key.';

create trigger plans_set_updated_at
  before update on public.plans
  for each row execute function public.set_updated_at();

create index plans_active_order on public.plans (is_active, sort_order);

-- --------------------------------------------------------------------- accès
-- RLS activée, rien d'ouvert par défaut. Deux lectures et une écriture.
alter table public.plans enable row level security;

revoke all on public.plans from public, anon, authenticated;
grant select on public.plans to anon, authenticated;
-- Pas de DELETE, pour personne : une formule se retire de la vente, elle ne
-- disparaît pas. L'administration n'a d'ailleurs aucune action de suppression.
grant insert, update on public.plans to authenticated;

-- Le site public et les familles ne voient que les formules ACTIVES. Une
-- formule en préparation (montant à confirmer, nom provisoire) n'existe pas
-- pour eux, même par l'API REST.
create policy plans_read_active on public.plans
  for select to anon, authenticated
  using (is_active);

create policy plans_read_admin on public.plans
  for select to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]));

create policy plans_insert_admin on public.plans
  for insert to authenticated
  with check (public.is_staff(array['admin']::public.staff_role[]));

create policy plans_update_admin on public.plans
  for update to authenticated
  using (public.is_staff(array['admin']::public.staff_role[]))
  with check (public.is_staff(array['admin']::public.staff_role[]));

-- ------------------------------------------- la clé Stripe gelée après usage
-- Une fois qu'un prix Stripe a été créé pour une formule, sa clé de recherche
-- ne change plus. La changer laisserait l'ancien prix ACTIF chez Stripe, sous
-- l'ancienne clé, sans que personne ne le voie — et un abonné pourrait y être
-- rattaché. Pour vendre sous une autre clé, on crée une nouvelle formule et on
-- retire l'ancienne de la vente.
create or replace function public.plans_freeze_lookup_key()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if old.stripe_price_id is not null
     and new.stripe_lookup_key is distinct from old.stripe_lookup_key then
    raise exception 'La clé du prix Stripe de la formule % ne peut plus changer : un prix Stripe existe déjà pour elle. Créez une nouvelle formule et retirez celle-ci de la vente.', old.code
      using errcode = 'OL060';
  end if;
  return new;
end;
$fn$;

comment on function public.plans_freeze_lookup_key is
  'Refuse de changer stripe_lookup_key une fois un prix Stripe créé (OL060) : l''ancien prix resterait actif chez Stripe sous l''ancienne clé.';

revoke execute on function public.plans_freeze_lookup_key() from public, anon, authenticated;

create trigger plans_freeze_lookup_key
  before update of stripe_lookup_key on public.plans
  for each row execute function public.plans_freeze_lookup_key();

-- ---------------------------------------------------------------------- audit
-- Chaque changement de formule est inscrit au journal, avec ce qui a changé.
-- Par un trigger, et non par l'écran : un import, un correctif direct ou une
-- autre interface demain sont tenus pareil.
create or replace function public.audit_plan_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old jsonb := case when tg_op = 'INSERT' then '{}'::jsonb else to_jsonb(old) end;
  v_new jsonb := case when tg_op = 'DELETE' then '{}'::jsonb else to_jsonb(new) end;
  v_changes jsonb := '{}'::jsonb;
  v_key text;
begin
  for v_key in
    select k from jsonb_object_keys(v_old || v_new) as k
     where k not in ('updated_at', 'created_at')
  loop
    if (v_old -> v_key) is distinct from (v_new -> v_key) then
      v_changes := v_changes
        || jsonb_build_object(v_key, jsonb_build_object('from', v_old -> v_key, 'to', v_new -> v_key));
    end if;
  end loop;

  perform public.record_audit(
    case tg_op when 'INSERT' then 'plan_created'
               when 'UPDATE' then 'plan_updated'
               else 'plan_deleted' end,
    'plan',
    coalesce(v_new ->> 'code', v_old ->> 'code'),
    v_changes
  );

  return null;
end;
$fn$;

revoke execute on function public.audit_plan_change() from public, anon, authenticated;

create trigger plans_audit
  after insert or update or delete on public.plans
  for each row execute function public.audit_plan_change();

-- ------------------------------------------------------------- démonstration
-- DEUX FORMULES DE DÉMONSTRATION, `is_demo`. Aucun montant n'est inventé ici :
--
--  * la MENSUELLE reprend exactement ce que le site affiche aujourd'hui (le
--    réglage `public_price_month_cents`) et la clé du prix Stripe déjà en place
--    (`subscription_price_lookup_key`) : rien ne change pour un visiteur ni
--    pour le paiement le jour de la migration. Ce montant n'a jamais été
--    confirmé par Ibrahima ; la formule est marquée de démonstration, et le
--    site l'annonce comme provisoire tant qu'elle l'est ;
--  * l'ANNUELLE n'a PAS de montant, et reste donc inactive : elle attend
--    qu'Ibrahima en décide un depuis l'administration.
--
-- Les lignes « ce que la formule contient » décrivent le produit tel qu'il
-- est. Texte provisoire, à valider par Aïda.
insert into public.plans (
  code, name, features, amount_cents, currency, billing_interval, trial_days,
  is_active, sort_order, stripe_lookup_key, is_demo
)
select
  'famille-mensuel',
  '{"fr": "Formule mensuelle", "en": "Monthly plan"}'::jsonb,
  '{"fr": ["Tous les exercices et toutes les lectures de son niveau", "Lecture à voix haute et police dys", "Sans publicité, sans traceur"],
    "en": ["Every exercise and reading for their level", "Read-aloud and a dyslexia-friendly font", "No advertising, no tracking"]}'::jsonb,
  (select (s.value #>> '{}')::integer from public.app_settings as s
    where s.key = 'public_price_month_cents'),
  coalesce((select s.value #>> '{}' from public.app_settings as s
             where s.key = 'public_price_currency'), 'EUR'),
  'month'::public.billing_interval,
  0,
  -- Active seulement si un montant existe à reprendre : sinon elle attend,
  -- comme l'annuelle.
  coalesce((select s.value is not null from public.app_settings as s
             where s.key = 'public_price_month_cents'), false),
  1,
  coalesce((select s.value #>> '{}' from public.app_settings as s
             where s.key = 'subscription_price_lookup_key'), 'overlearn_famille_mensuel'),
  true
union all
select
  'famille-annuel',
  '{"fr": "Formule annuelle", "en": "Yearly plan"}'::jsonb,
  '{"fr": ["Tous les exercices et toutes les lectures de son niveau", "Lecture à voix haute et police dys", "Sans publicité, sans traceur"],
    "en": ["Every exercise and reading for their level", "Read-aloud and a dyslexia-friendly font", "No advertising, no tracking"]}'::jsonb,
  null,
  'EUR',
  'year'::public.billing_interval,
  0,
  false,
  2,
  'overlearn_famille_annuel',
  true
on conflict (code) do nothing;

-- --------------------------------------------- les réglages de prix s'en vont
-- Le site public, l'écran d'abonnement et le paiement lisent maintenant
-- `plans`. Laisser ces trois réglages dans l'administration, c'était laisser
-- Aïda modifier un prix qui ne s'affiche plus nulle part — et croire l'avoir
-- changé. Leur valeur vit désormais dans la formule de démonstration.
delete from public.app_settings
 where key in ('public_price_month_cents', 'public_price_currency', 'subscription_price_lookup_key');
