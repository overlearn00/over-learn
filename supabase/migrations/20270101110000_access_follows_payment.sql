-- L'ACCÈS SUIT CE QUI EST PAYÉ, ET LA BASE LE TIENT (ADR 0099).
--
-- 1. Le droit d'accès se lit sur la période PAYÉE, et non sur la période facturée.
-- 2. Accès fermé : la lecture se ferme aussi, et pas seulement les séries. Ce que l'enfant
--    a fait, l'espace parent et la démonstration restent ouverts.
-- 3. Un abonnement dont on n'a plus de nouvelles ne reste pas ouvert pour toujours.
--
-- Aucune donnée d'une famille n'est effacée. `now()` : durées techniques et fenêtre de
-- publication, comme dans les fonctions d'origine. Le droit d'accès se calcule sur
-- `app_now`.

-- =========================================================== ce qui est payé
alter table public.stripe_subscriptions
  add column paid_until timestamptz,
  add column refunded boolean not null default false,
  add column checked_at timestamptz;

comment on column public.stripe_subscriptions.paid_until is
  'Fin de la dernière période PAYÉE. Stripe avance current_period_end dès la facture, payée ou non.';
comment on column public.stripe_subscriptions.refunded is
  'Le dernier paiement a été remboursé en entier.';
comment on column public.stripe_subscriptions.checked_at is
  'Dernière lecture chez Stripe. NULL : à relire en premier par la tâche planifiée.';

alter table public.subscriptions
  add column paid_until timestamptz,
  add column refunded boolean not null default false;

-- L'existant : on ne sait pas encore ce qui a été payé. Le doute profite à la famille,
-- jusqu'à la relecture chez Stripe. Seul un paiement en retard dit déjà que la période en
-- cours ne l'est pas.
update public.stripe_subscriptions as s
   set paid_until = case
     when s.stripe_status in ('past_due', 'unpaid') then s.current_period_end - case
       when exists (select 1 from public.plans as p
                     where p.stripe_lookup_key = s.price_lookup_key and p.billing_interval = 'year')
         then interval '1 year' else interval '1 month' end
     else s.current_period_end
   end;
update public.subscriptions as s
   set paid_until = coalesce(
     (select m.paid_until from public.stripe_subscriptions as m
       where m.stripe_subscription_id = s.stripe_subscription_id),
     s.current_period_end);

-- ================================================================== réglages
insert into public.app_settings (key, value, description, editor) values
  ('subscription_grace_days', '7',
   'Jours d''accès gardés quand un paiement est refusé, ou quand le renouvellement n''est pas confirmé.',
   '{"kind": "int", "min": 1, "max": 30, "group": "abonnement"}')
on conflict (key) do nothing;

-- « À l'expiration : read_only ou blocked » ne fermait rien de plus : aucun client ne le
-- lisait. Le choix est fait : les exercices et la lecture se ferment, les progrès restent.
-- Un réglage qui ne règle rien trompe celui qui le change. `access_state` rend toujours
-- `read_only`, que les applications installées savent décoder.
delete from public.app_settings where key = 'subscription_expiry_behavior';

-- ============================================================ le droit d'accès
-- JUSQU'À QUAND CET ABONNEMENT OUVRE. NULL : il n'ouvre pas. La règle est écrite une fois,
-- pour le droit d'accès et pour ce que l'écran en dit.
--
--   remboursé en entier     fermé ;
--   actif, en essai         jusqu'à la fin de la période, plus le délai : le
--                           renouvellement arrive par un événement, et un événement peut
--                           se perdre ;
--   en retard               la période payée, plus le délai ;
--   résilié                 la période payée, pas un jour de plus ;
--   impayé, suspendu, inachevé   fermé.
create function public.subscription_opens_until(p_row public.subscriptions)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $fn$
  select case
    when p_row.refunded then null
    when p_row.stripe_status in ('unpaid', 'paused', 'incomplete', 'incomplete_expired') then null
    when p_row.status in ('active', 'trialing') then
      -- Sans date, c'est un accès posé à la main : Stripe en donne toujours une.
      coalesce(p_row.current_period_end + g.grace, 'infinity')
    when p_row.status = 'past_due' then p_row.paid_until + g.grace
    when p_row.status = 'canceled' then p_row.paid_until
  end
    from (select make_interval(days => public.app_setting_int('subscription_grace_days', 7)) as grace) as g
$fn$;

comment on function public.subscription_opens_until is
  'Jusqu''à quand cet abonnement ouvre l''accès, essai du compte non compris. INTERNE.';

create or replace function public.has_active_access(p_parent_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_now timestamptz := public.app_now(p_parent_id);
  v_row public.subscriptions;
  v_created timestamptz;
  v_trial_days integer := public.app_setting_int('subscription_trial_days', 7);
begin
  select * into v_row from public.subscriptions where parent_id = p_parent_id;

  -- Un remboursement total ferme tout, essai compris.
  if v_row.refunded then
    return false;
  end if;

  if public.subscription_opens_until(v_row) > v_now then
    return true;
  end if;

  if v_trial_days > 0 then
    select created_at into v_created from public.parents where id = p_parent_id;
    return coalesce(v_created + make_interval(days => v_trial_days) > v_now, false);
  end if;

  return false;
end;
$fn$;

-- La même question, pour soi seulement : c'est elle qu'une politique peut poser.
create function public.my_access_is_open()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select auth.uid() is not null and public.has_active_access(auth.uid())
$fn$;

comment on function public.my_access_is_open is
  'L''accès de l''appelant est-il ouvert ? Employée par les politiques de lecture du contenu.';

-- ================================================================== les alertes
alter table public.billing_alerts drop constraint billing_alerts_kind;
alter table public.billing_alerts add constraint billing_alerts_kind check (
  kind in ('double_subscription', 'unlinked_subscription', 'refund_due', 'refunded_running')
);

create or replace function public.project_subscription(p_parent_id uuid)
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
              when stripe_status in ('active', 'trialing') and not refunded then 0
              when stripe_status = 'past_due' then 1
              when stripe_status in ('active', 'trialing') then 2
              when stripe_status in ('unpaid', 'paused') then 3
              when stripe_status = 'canceled' then 4
              else 5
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
    current_period_end, cancel_at, trial_end, paid_until, refunded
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
    v_row.trial_end, v_row.paid_until, v_row.refunded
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
        trial_end = excluded.trial_end,
        paid_until = excluded.paid_until,
        refunded = excluded.refunded;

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

  -- Remboursé, mais toujours en cours : l'accès est fermé et Stripe prélèvera de nouveau.
  -- Ce n'est pas à nous de résilier sans qu'on le demande ; c'est à quelqu'un de regarder.
  insert into public.billing_alerts (kind, parent_id, stripe_reference)
  select 'refunded_running', s.parent_id, s.stripe_subscription_id
    from public.stripe_subscriptions as s
   where s.parent_id = p_parent_id and s.refunded and s.cancel_at is null
     and public.stripe_status_is_live(s.stripe_status)
  on conflict do nothing;

  update public.billing_alerts as a set resolved_at = now()
   where a.kind = 'refunded_running' and a.parent_id = p_parent_id and a.resolved_at is null
     and not exists (
       select 1 from public.stripe_subscriptions as s
        where s.stripe_subscription_id = a.stripe_reference and s.refunded
          and s.cancel_at is null and public.stripe_status_is_live(s.stripe_status)
     );
end;
$fn$;

create or replace function public.apply_stripe_subscription(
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
    -- Remboursé : l'alerte se ferme seule.
    if (p_subscription ->> 'refunded')::boolean then
      update public.billing_alerts set resolved_at = now()
       where kind = 'refund_due' and stripe_reference = v_id and resolved_at is null;
    end if;

    if v_live or v_status = 'incomplete' then
      -- Payé une fois le compte effacé : arrêter ne suffit pas, l'argent est à rendre.
      -- Une minute de marge entre les deux horloges. Jamais deux fois la même alerte.
      if v_status = 'active'
         and (p_subscription ->> 'created')::timestamptz >= v_deleted_at - interval '1 minute'
         and not exists (
           select 1 from public.stripe_cancellations where stripe_reference = v_id
         ) then
        insert into public.billing_alerts (kind, stripe_reference) values ('refund_due', v_id);
      end if;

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
    current_period_end, cancel_at, trial_end, stripe_created_at, applied_ticket,
    paid_until, refunded, checked_at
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
    p_ticket,
    -- Une version du site qui ne lit pas encore les factures n'envoie rien : on garde ce
    -- qu'on savait, sinon la fin de la période. `paid_until` présent et nul : rien de payé.
    (p_subscription ->> case when p_subscription ? 'paid_until' then 'paid_until'
                             else 'current_period_end' end)::timestamptz,
    coalesce((p_subscription ->> 'refunded')::boolean, false),
    now()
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
        paid_until = case
          when p_subscription ? 'paid_until' then excluded.paid_until
          else coalesce(s.paid_until, excluded.paid_until)
        end,
        refunded = case when p_subscription ? 'refunded' then excluded.refunded else s.refunded end,
        checked_at = excluded.checked_at,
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

-- ============================================================== le rapprochement
-- CE QU'IL FAUT RELIRE CHEZ STRIPE. Un événement peut se perdre : chaque contrat qui
-- compte encore est relu une fois par jour, et plus tôt si son échéance est passée.
create function public.stripe_subscriptions_to_check(p_limit integer default 50)
returns setof text
language sql
stable
security definer
set search_path = ''
as $fn$
  select s.stripe_subscription_id
    from public.stripe_subscriptions as s
   where (
           public.stripe_status_is_live(s.stripe_status)
           or s.stripe_status = 'incomplete'
           or (s.stripe_status = 'canceled' and s.paid_until > now())
         )
     and (
           s.checked_at is null
           or s.checked_at < now() - interval '20 hours'
           or (s.current_period_end < now() and s.checked_at < now() - interval '1 hour')
         )
   order by s.checked_at nulls first
   limit greatest(1, least(coalesce(p_limit, 50), 200))
$fn$;

comment on function public.stripe_subscriptions_to_check is
  'Les contrats à relire chez Stripe, du plus ancien au plus récent. Serveur uniquement.';

-- ======================================================= la lecture se ferme aussi
-- LES TABLES. L'équipe garde ses propres politiques. `(select …)` : la question est posée
-- une fois par requête, pas une fois par ligne.
alter policy exercises_read_published on public.exercises
  using (
    status = 'published' and (publish_at is null or publish_at <= now())
    and (select public.my_access_is_open())
  );
alter policy texts_read_published on public.texts
  using (
    status = 'published' and (publish_at is null or publish_at <= now())
    and (select public.my_access_is_open())
  );
alter policy lessons_read_published on public.lessons
  using (
    status = 'published' and (publish_at is null or publish_at <= now())
    and (select public.my_access_is_open())
  );

-- LES FONCTIONS. Elles passent au-dessus des politiques : le contrôle doit y être écrit.
--
-- `daily_exercise` et `resume_reading` ne refusent PAS, exprès : elles nomment une matière
-- ou un titre, jamais un contenu, et l'accueil des applications installées se charge en
-- tout ou rien. Un refus y cacherait l'écran entier. La porte suivante, elle, est fermée.
create or replace function public.resource_detail(p_resource_type text, p_slug text, p_lang text DEFAULT 'fr'::text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_lang text := coalesce(p_lang, 'fr');
  v_id uuid;
  v_slug text;
  v_title jsonb;
  v_subject text;
  v_level text;
  v_media_path text;
  v_media_alt jsonb;
begin
  -- LE DROIT D'ACCÈS, ICI ET PAS DANS L'ÉCRAN : l'API est publique, et trois clients
  -- l'appellent. Même refus que pour une série.
  if auth.uid() is not null
     and not public.is_staff(array['admin', 'editor']::public.staff_role[])
     and not public.has_active_access(auth.uid()) then
    raise exception 'Abonnement nécessaire pour lire.' using errcode = 'OL020';
  end if;

  -- LA FENÊTRE DE PUBLICATION EST POSÉE ICI, UNE FOIS.
  --
  -- `security definer` passe au-dessus de la RLS : le filtre doit donc être
  -- écrit, il ne peut pas être hérité. C'est exactement ce qui le rend utile —
  -- un compte de l'équipe qui ouvre le mode enfant verrait sinon les brouillons
  -- par sa RLS d'écriture, et un enfant ne doit pas lire une leçon selon qui
  -- tient l'appareil.
  --
  -- LA JOINTURE SUR `media` EST UNE JOINTURE EXTERNE, ET SON FILTRE EST DANS LA
  -- CONDITION DE JOINTURE, pas dans le `where` : écrit dans le `where`, le
  -- `m.status = 'published'` ferait disparaître la RESSOURCE ENTIÈRE dès que
  -- son image est en brouillon. C'est la faute classique de cette jointure, et
  -- le test pgTAP la tente.
  if p_resource_type = 'text' then
    select t.id, t.slug, t.title, t.subject_code, t.level_code, m.path, m.alt
      into v_id, v_slug, v_title, v_subject, v_level, v_media_path, v_media_alt
      from public.texts as t
      left join public.media as m
        on m.id = t.media_id
       and m.status = 'published'
     where t.slug = p_slug
       and t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now());
  elsif p_resource_type = 'lesson' then
    select l.id, l.slug, l.title, l.subject_code, l.level_code, m.path, m.alt
      into v_id, v_slug, v_title, v_subject, v_level, v_media_path, v_media_alt
      from public.lessons as l
      left join public.media as m
        on m.id = l.media_id
       and m.status = 'published'
     where l.slug = p_slug
       and l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now());
  else
    -- UN TYPE INCONNU EST UNE FAUTE D'APPEL, PAS UN REFUS MONTRÉ À L'ENFANT.
    --
    -- D'où un SQLSTATE standard (22023, « invalid_parameter_value ») et NON un
    -- code `OLxxx` : les codes du projet ont chacun une clé `error.OLxxx` dans
    -- `ui_strings`, parce qu'ils finissent sous les yeux d'un parent. Ici il
    -- n'y a rien à montrer — aucun écran ne demande un type qui n'existe pas,
    -- et s'il le fait, c'est le code qu'il faut corriger. Le client rend son
    -- message générique, ce qui est le comportement juste pour un cas qui ne
    -- devrait jamais arriver.
    raise exception 'Type de ressource inconnu : %', p_resource_type
      using errcode = '22023';
  end if;

  -- RIEN TROUVÉ RESTE UN `null`, PAS UNE ERREUR. Une ressource dépubliée
  -- pendant qu'un enfant la lit doit rendre « introuvable » et non « échec » :
  -- l'écran dit alors quelque chose de vrai, et propose la sortie.
  if v_id is null then
    return null;
  end if;

  return jsonb_build_object(
    'resource_type', p_resource_type,
    'resource_id', v_id,
    'slug', v_slug,
    'title', v_title,
    'subject_code', v_subject,
    'level_code', v_level,
    -- `null` quand il n'y a pas d'image, ou quand sa fiche n'est pas publiée.
    -- Les deux cas sont NORMAUX et se rendent de la même façon : l'écran
    -- n'affiche pas d'illustration, et ne montre pas d'image cassée.
    'media_path', v_media_path,
    -- Le texte de remplacement reste un JSONB par langue, comme tout champ
    -- traduisible : l'appelant applique la même cascade (langue demandée, puis
    -- repli français) que partout ailleurs. Pas d'image, pas de texte.
    'media_alt', v_media_alt,
    'pages', public.resource_pages(p_resource_type, v_id, v_lang)
  );
end;
$fn$;

create or replace function public.resource_pages(p_resource_type text, p_resource_id uuid, p_lang text DEFAULT 'fr'::text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_chars integer := public.app_setting_int('reading_page_chars', 900);
  v_body text;
  v_content jsonb;
  v_pages jsonb := '[]'::jsonb;
  v_section jsonb;
begin
  -- LE DROIT D'ACCÈS, ICI ET PAS DANS L'ÉCRAN : l'API est publique, et trois clients
  -- l'appellent. Même refus que pour une série.
  if auth.uid() is not null
     and not public.is_staff(array['admin', 'editor']::public.staff_role[])
     and not public.has_active_access(auth.uid()) then
    raise exception 'Abonnement nécessaire pour lire.' using errcode = 'OL020';
  end if;

  if p_resource_type = 'text' then
    select coalesce(t.body ->> p_lang, t.body ->> 'fr')
      into v_body
      from public.texts as t
     where t.id = p_resource_id
       and t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now());

    if v_body is null then
      return '[]'::jsonb;
    end if;

    return (
      select coalesce(
               jsonb_agg(jsonb_build_object('heading', null, 'body', page.value)),
               '[]'::jsonb
             )
        from jsonb_array_elements_text(public.paginate_body(v_body, v_chars)) as page
    );
  end if;

  if p_resource_type = 'lesson' then
    select coalesce(l.content -> p_lang, l.content -> 'fr')
      into v_content
      from public.lessons as l
     where l.id = p_resource_id
       and l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now());

    if v_content is null then
      return '[]'::jsonb;
    end if;

    -- Une section = une page, dans l'ordre voulu par l'autrice.
    for v_section in select value from jsonb_array_elements(v_content -> 'sections') loop
      v_pages := v_pages || jsonb_build_object(
        'heading', v_section ->> 'heading',
        'body', v_section ->> 'body',
        'kind', v_section ->> 'kind'
      );
    end loop;

    return v_pages;
  end if;

  raise exception 'Type de ressource inconnu : %.', p_resource_type using errcode = 'OL035';
end;
$fn$;

create or replace function public.child_library(p_child_id uuid, p_subject_code text DEFAULT NULL::text, p_resource_type text DEFAULT NULL::text, p_lang text DEFAULT 'fr'::text)
returns TABLE(resource_type text, resource_id uuid, slug text, title jsonb, summary jsonb, subject_code text, level_code text, pages_total integer, last_page integer, pages_read integer, completed boolean)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_level text;
  v_chars integer := public.app_setting_int('reading_page_chars', 900);
  v_lang text := coalesce(p_lang, 'fr');
begin
  select c.parent_id, c.level_code into v_parent_id, v_level
    from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour lire.' using errcode = 'OL020';
  end if;

  return query
  with ressources as (
    select 'text'::text as rtype,
           t.id as rid,
           t.slug as rslug,
           t.title as rtitle,
           null::jsonb as rsummary,
           t.subject_code as rsubject,
           t.level_code as rlevel,
           greatest(
             jsonb_array_length(public.paginate_body(
               coalesce(t.body ->> v_lang, t.body ->> 'fr', ''), v_chars)),
             1
           ) as rpages,
           t.created_at as rcreated
      from public.texts as t
     where t.status = 'published'
       and (t.publish_at is null or t.publish_at <= now())
       and t.level_code = v_level
    union all
    select 'lesson'::text,
           l.id,
           l.slug,
           l.title,
           -- Le résumé est rendu en JSONB par langue, comme tout champ
           -- traduisible du projet : l'appelant applique la même cascade
           -- (langue demandée, repli français) que partout ailleurs.
           jsonb_strip_nulls(jsonb_build_object(
             'fr', l.content #>> '{fr,summary}',
             v_lang, l.content #>> array[v_lang, 'summary']
           )),
           l.subject_code,
           l.level_code,
           greatest(
             jsonb_array_length(coalesce(l.content #> array[v_lang, 'sections'],
                                         l.content #> '{fr,sections}')),
             1
           ),
           l.created_at
      from public.lessons as l
     where l.status = 'published'
       and (l.publish_at is null or l.publish_at <= now())
       and l.level_code = v_level
  )
  select r.rtype,
         r.rid,
         r.rslug,
         r.rtitle,
         r.rsummary,
         r.rsubject,
         r.rlevel,
         r.rpages::integer,
         coalesce(rp.last_page, 0)::integer,
         coalesce(array_length(rp.pages_seen, 1), 0)::integer,
         rp.completed_at is not null
    from ressources as r
    left join public.reading_progress as rp
      on rp.child_id = p_child_id
     and rp.resource_type = r.rtype
     and rp.resource_id = r.rid
   where (p_subject_code is null or r.rsubject = p_subject_code)
     and (p_resource_type is null or r.rtype = p_resource_type)
   order by r.rcreated desc, r.rslug;
end;
$fn$;

create or replace function public.record_reading_progress(p_child_id uuid, p_resource_type text, p_resource_id uuid, p_page integer, p_lang text DEFAULT 'fr'::text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_pages jsonb;
  v_total integer;
  v_now timestamptz;
  v_seen smallint[];
  v_completed timestamptz;
begin
  select c.parent_id into v_parent_id from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour lire.' using errcode = 'OL020';
  end if;

  -- Le nombre de pages vient de la ressource, jamais du client : sinon
  -- « 1 page sur 1 » suffirait à marquer n'importe quoi comme terminé.
  --
  -- Et il vient de la LANGUE LUE. Une traduction peut ne pas avoir le même
  -- nombre de paragraphes que le français : compter les pages du français
  -- pendant qu'un enfant lit l'anglais ferait refuser sa dernière page. En
  -- changeant de langue, `pages_total` est donc recalculé et les pages vues
  -- au-delà sont écartées — l'avancement se répare tout seul au lieu de
  -- mentir.
  v_pages := public.resource_pages(p_resource_type, p_resource_id, coalesce(p_lang, 'fr'));
  v_total := jsonb_array_length(v_pages);

  if v_total = 0 then
    raise exception 'Ressource introuvable ou non publiée.' using errcode = 'OL034';
  end if;

  if p_page < 1 or p_page > v_total then
    raise exception 'Page % hors de la ressource (% pages).', p_page, v_total
      using errcode = 'OL052';
  end if;

  v_now := public.app_now(v_parent_id);

  insert into public.reading_progress as rp (
    child_id, resource_type, resource_id, pages_total, last_page, pages_seen,
    started_at, updated_at
  ) values (
    p_child_id, p_resource_type, p_resource_id, v_total, p_page,
    array[p_page::smallint], v_now, v_now
  )
  on conflict (child_id, resource_type, resource_id) do update
     set pages_total = v_total,
         last_page = least(p_page, v_total)::smallint,
         pages_seen = (
           select coalesce(array_agg(distinct page order by page), array[]::smallint[])
             from unnest(rp.pages_seen || p_page::smallint) as page
            where page <= v_total
         ),
         updated_at = v_now
   returning rp.pages_seen, rp.completed_at into v_seen, v_completed;

  -- Terminé : toutes les pages vues. La date ne se réécrit pas — on garde la
  -- PREMIÈRE fois où l'enfant a fini, c'est elle qui a du sens.
  if v_completed is null and coalesce(array_length(v_seen, 1), 0) >= v_total then
    update public.reading_progress as rp
       set completed_at = v_now
     where rp.child_id = p_child_id
       and rp.resource_type = p_resource_type
       and rp.resource_id = p_resource_id;
    v_completed := v_now;
  end if;

  return jsonb_build_object(
    'pages_total', v_total,
    'last_page', least(p_page, v_total),
    'pages_read', coalesce(array_length(v_seen, 1), 0),
    'completed', v_completed is not null
  );
end;
$fn$;

create or replace function public.practice_session_view(p_session_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_session public.attempt_sessions%rowtype;
  v_max_tries integer;
  v_types public.exercise_type[];
  v_items jsonb;
  v_current uuid;
  v_settled integer;
  v_total integer;
  v_open boolean;
begin
  -- LA MÊME PORTE QUE `attempt_session_state`, et le même code d'erreur : une
  -- série devinée ne doit pas se distinguer d'une série inexistante.
  select s.* into v_session
    from public.attempt_sessions as s
   where s.id = p_session_id;

  select c.parent_id into v_parent_id
    from public.children as c
   where c.id = v_session.child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  -- Une série EN COURS pose des questions : elle demande un accès ouvert. Une série
  -- TERMINÉE raconte ce que l'enfant a fait, et cela reste à lui : on rend alors les
  -- seules questions qu'il a vues.
  v_open := public.has_active_access(v_parent_id);
  if not v_open and v_session.ended_at is null then
    raise exception 'Abonnement nécessaire pour continuer les exercices.' using errcode = 'OL020';
  end if;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  /*
    LE FILTRE DE TYPE — la première des trois conclusions.

    Un positionnement qui servirait les questions d'entraînement ne
    positionnerait rien ; et une question de compréhension détachée de son
    texte arriverait sans le passage à lire.
  */
  v_types := case
    when v_session.kind = 'placement' then array['positioning']::public.exercise_type[]
    when v_session.text_id is not null then array['comprehension']::public.exercise_type[]
    else array['reformulation', 'comprehension']::public.exercise_type[]
  end;

  with questions as (
    select e.id,
           e.type,
           e.subject_code,
           e.text_id,
           e.content,
           t.slug as text_slug,
           row_number() over (order by e.created_at, e.code, e.id) as position
      from public.exercises as e
      left join public.texts as t on t.id = e.text_id
     where e.status = 'published'
       and (e.publish_at is null or e.publish_at <= now())
       and e.level_code = v_session.level_code
       and e.type = any (v_types)
       and (v_session.subject_code is null or e.subject_code = v_session.subject_code)
       and (v_session.text_id is null or e.text_id = v_session.text_id)
  ),
  state as (
    select a.exercise_id,
           -- Les ESSAIS sont les réponses : un saut n'en est pas un. Même
           -- comptage que `record_attempt` et `attempt_session_state`, parce
           -- qu'une troisième vérité sur « combien d'essais » serait une de
           -- trop.
           count(*) filter (where a.outcome = 'answered')::int as tries,
           bool_or(a.is_correct) as correct,
           bool_or(a.outcome = 'skipped') as skipped
      from public.attempts as a
     where a.session_id = p_session_id
     group by a.exercise_id
  ),
  merged as (
    select q.id,
           q.position,
           q.type,
           q.subject_code,
           q.text_id,
           q.text_slug,
           q.content,
           coalesce(s.tries, 0) as tries,
           coalesce(s.correct, false) as correct,
           coalesce(s.skipped, false) as skipped,
           -- LA DEUXIÈME CONCLUSION. Sautée vaut réglée : on l'a écartée, on
           -- ne la repose pas.
           coalesce(s.correct, false)
             or coalesce(s.skipped, false)
             or coalesce(s.tries, 0) >= v_max_tries as settled
      from questions as q
      left join state as s on s.exercise_id = q.id
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           -- LA QUESTION EST RENDUE DANS LA FORME QUE LES CLIENTS SAVENT
           -- DÉJÀ LIRE : les mêmes noms de champs que la table, et la
           -- jointure du texte sous la forme d'un objet `texts`. Les deux
           -- décodeurs qui existent (`localizeExercise` sur le web,
           -- `ExerciseRow` sur iOS) marchent alors sans traduction de plus —
           -- et une couche de traduction, c'est un endroit où divergent.
           'id', m.id,
           'position', m.position,
           'type', m.type,
           'subject_code', m.subject_code,
           'text_id', m.text_id,
           'texts', case
                      when m.text_slug is null then null
                      else jsonb_build_object('slug', m.text_slug)
                    end,
           'content', m.content,
           'tries', m.tries,
           'correct', m.correct,
           'skipped', m.skipped,
           'settled', m.settled
         ) order by m.position)
           filter (where v_open or m.tries > 0 or m.skipped), '[]'::jsonb),
         count(*) filter (where m.settled)::int,
         count(*)::int,
         -- LA TROISIÈME CONCLUSION : la première non réglée, dans l'ordre de la
         -- base. Une série close n'a plus de question en cours, même s'il
         -- restait des questions à poser : c'est l'enfant qui a arrêté.
         (select m2.id
            from merged as m2
           where not m2.settled
             and v_session.ended_at is null
           order by m2.position
           limit 1)
    into v_items, v_settled, v_total, v_current
    from merged as m;

  return jsonb_build_object(
    'session', jsonb_build_object(
      'id', v_session.id,
      'child_id', v_session.child_id,
      'kind', v_session.kind,
      'subject_code', v_session.subject_code,
      'level_code', v_session.level_code,
      'text_id', v_session.text_id,
      'started_at', v_session.started_at,
      'ended_at', v_session.ended_at
    ),
    'ended', v_session.ended_at is not null,
    'max_tries', v_max_tries,
    'show_timer', public.app_setting_bool('attempts_show_timer_to_child', false),
    'items', v_items,
    'settled_count', v_settled,
    'total', v_total,
    'current_exercise_id', v_current
  );
end;
$fn$;

-- ------------------------------------------------------------------ exécution
revoke execute on function
  public.subscription_opens_until(public.subscriptions),
  public.my_access_is_open(),
  public.stripe_subscriptions_to_check(integer)
  from public, anon, authenticated;
grant execute on function public.my_access_is_open() to authenticated;
grant execute on function public.stripe_subscriptions_to_check(integer) to service_role;

-- =========================================================== ce que lit l'écran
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
  v_now timestamptz;
  v_until timestamptz;
begin
  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Compte inconnu ou hors de cette session.' using errcode = 'OL010';
  end if;

  select created_at into v_created from public.parents where id = v_parent_id;
  select * into v_row from public.subscriptions where parent_id = v_parent_id;

  v_running := coalesce(v_row.status in ('active', 'trialing'), false);
  v_ending := v_running and v_row.cancel_at is not null;
  v_now := public.app_now(v_parent_id);
  v_until := public.subscription_opens_until(v_row);

  return jsonb_build_object(
    'has_access', public.has_active_access(v_parent_id),
    'status', case when v_ending then 'canceled' else coalesce(v_row.status::text, 'none') end,
    'child_count', coalesce(v_row.child_count, 0),
    'current_period_end', case
      when v_row.refunded then null
      when v_ending then v_row.cancel_at
      when v_running then v_row.current_period_end
      -- « Accès ouvert jusqu'au » : seulement si c'est vrai.
      when v_row.status = 'canceled' and v_until > v_now then v_until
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
      when v_running and v_row.current_period_end > v_now
           and (v_row.cancel_at is null or v_row.cancel_at > v_row.current_period_end)
        then v_row.current_period_end
      else null
    end,
    -- Paiement en retard : jusqu'à quand l'accès tient. NULL : il est déjà fermé.
    'grace_ends_at', case when v_row.status = 'past_due' and v_until > v_now then v_until end,
    'refunded', coalesce(v_row.refunded, false),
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
    'expiry_behavior', 'read_only',
    'max_children', public.app_setting_int('max_children_per_account', 2)
  );
end;
$fn$;
