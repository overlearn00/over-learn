-- L'ACCÈS SUIT CE QUI EST PAYÉ (ADR 0099).
--
-- Trois questions : quand l'accès est-il ouvert, que ferme-t-il, et que reste-t-il quand
-- Stripe ne donne plus de nouvelles.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- ------------------------------------------------------------------ fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
)
select '00000000-0000-0000-0000-000000000000', u.id::uuid, 'authenticated', 'authenticated',
       u.email, '', now(), now(), '', '', '', '', '', '', '', ''
  from (values
    ('00000000-0000-4000-8000-0000000e2a01', 'y2.famille@overlearn.test'),
    ('00000000-0000-4000-8000-0000000e2a02', 'y2.equipe@overlearn.test')
  ) as u (id, email);

-- L'essai gratuit des deux comptes est écoulé depuis longtemps.
update public.parents set created_at = now() - interval '60 days'
 where id in ('00000000-0000-4000-8000-0000000e2a01', '00000000-0000-4000-8000-0000000e2a02');
insert into public.staff_members (user_id, role)
values ('00000000-0000-4000-8000-0000000e2a02', 'editor');

insert into public.children (id, parent_id, first_name, level_code)
values ('00000000-0000-4000-8000-0000000e2c01', '00000000-0000-4000-8000-0000000e2a01', 'Awa', 'ce2');

insert into public.themes (slug, label, sort_order, status)
values ('y2', '{"fr":"Thème"}', 961, 'published');
insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status)
values ('00000000-0000-4000-8000-0000000e2d01', 'y2-texte', 'francais', 'ce2', 'y2',
        '{"fr":"Un texte"}', '{"fr":"Un corps de texte."}', 'published');
insert into public.lessons (id, slug, subject_code, level_code, title, content, status)
values ('00000000-0000-4000-8000-0000000e2d02', 'y2-lecon', 'maths', 'ce2', '{"fr":"Une leçon"}',
        '{"fr":{"summary":"Résumé.","sections":[{"heading":"Notion","body":"Un corps.","kind":"notion"}]}}',
        'published');
insert into public.exercises (id, type, subject_code, level_code, content, correct_choice_id, status)
select e.id::uuid, 'reformulation', 'francais', 'ce2',
       '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],"explanation":"Parce que a."}}',
       'a', 'published'
  from (values ('00000000-0000-4000-8000-0000000e2e01'), ('00000000-0000-4000-8000-0000000e2e02')) as e (id);

-- Une série terminée, avec une réponse ; une série en cours.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at, ended_at)
values
  ('00000000-0000-4000-8000-0000000e2f01', '00000000-0000-4000-8000-0000000e2c01', 'practice',
   'francais', 'ce2', now() - interval '2 days', now() - interval '47 hours'),
  ('00000000-0000-4000-8000-0000000e2f02', '00000000-0000-4000-8000-0000000e2c01', 'practice',
   'francais', 'ce2', now() - interval '1 hour', null);
insert into public.attempts (session_id, child_id, exercise_id, attempt_no, answer, is_correct, started_at, answered_at)
values ('00000000-0000-4000-8000-0000000e2f01', '00000000-0000-4000-8000-0000000e2c01',
        '00000000-0000-4000-8000-0000000e2e01', 1, '{"choice_id":"a"}', true,
        now() - interval '2 days', now() - interval '2 days');

-- Une lecture de Stripe, telle que le site l'écrit. Les dates sont en jours.
create function pg_temp.lu(p_status text, p_end integer, p_paid integer, p_refunded boolean default false)
returns boolean language plpgsql as $fn$
begin
  perform public.apply_stripe_subscription(
    public.stripe_sync_ticket(), '00000000-0000-4000-8000-0000000e2a01',
    jsonb_build_object(
      'id', 'sub_y2', 'customer', 'cus_y2', 'status', p_status,
      'created', now() - interval '40 days',
      'current_period_end', now() + make_interval(days => p_end),
      'paid_until', now() + make_interval(days => p_paid),
      'refunded', p_refunded
    ));
  return public.has_active_access('00000000-0000-4000-8000-0000000e2a01');
end;
$fn$;

create function pg_temp.comme(p_id text) returns void language sql as $fn$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2')::text, true);
$fn$;

-- ============================================================ quand c'est ouvert
select ok(not pg_temp.lu('incomplete', 30, null), 'Un premier paiement inachevé n''ouvre rien');
select ok(not pg_temp.lu('canceled', 30, null), 'Ni une fois annulé : aucune période n''a été payée');
select ok(pg_temp.lu('active', 20, 20), 'Actif : ouvert');
select ok(pg_temp.lu('trialing', 20, 20), 'En essai chez Stripe : ouvert');
select ok(pg_temp.lu('active', -6, -6), 'Actif, échéance passée sans nouvelle : le délai court');
select ok(not pg_temp.lu('active', -8, -8), 'Actif, mais plus aucune nouvelle : fermé');
select ok(pg_temp.lu('past_due', 24, -6), 'Paiement en retard : ouvert pendant le délai');
select ok(not pg_temp.lu('past_due', 22, -8), 'Délai écoulé : fermé, même si la période facturée court');
select ok(not pg_temp.lu('unpaid', 24, -6), 'Impayé : fermé');
select ok(not pg_temp.lu('paused', 24, 24), 'Suspendu : fermé');
select ok(not pg_temp.lu('incomplete_expired', 24, null), 'Premier paiement expiré : fermé');
select ok(pg_temp.lu('canceled', 10, 10), 'Résilié : ouvert jusqu''à la fin de la période payée');
select ok(not pg_temp.lu('canceled', 24, -1), 'Résilié sur une période impayée : fermé, sans délai');
select ok(not pg_temp.lu('active', 20, 20, true), 'Remboursé en entier : fermé');
select ok(not pg_temp.lu('canceled', 20, 20, true), 'Remboursé puis résilié : fermé');

update public.parents set created_at = now() where id = '00000000-0000-4000-8000-0000000e2a01';
select ok(not pg_temp.lu('active', 20, 20, true), 'L''essai du compte ne rouvre pas un accès remboursé');
select ok(pg_temp.lu('unpaid', 20, -10), 'Mais il reste dû à qui n''a pas été remboursé');
update public.parents set created_at = now() - interval '60 days'
 where id = '00000000-0000-4000-8000-0000000e2a01';

update public.app_settings set value = '2' where key = 'subscription_grace_days';
select ok(not pg_temp.lu('past_due', 27, -3), 'Le délai est réglable');
update public.app_settings set value = '7' where key = 'subscription_grace_days';
select throws_ok(
  $$update public.app_settings set value = '0' where key = 'subscription_grace_days'$$, '23514', null,
  'Il ne tombe pas à zéro : un renouvellement met un moment à être confirmé');
select is(
  (select count(*)::int from public.app_settings where key = 'subscription_expiry_behavior'), 0,
  'Le réglage qui ne réglait rien a disparu');

-- Une version du site qui ne lit pas encore les factures n'efface pas ce qu'on savait.
select pg_temp.lu('past_due', 24, -8);
select public.apply_stripe_subscription(
  public.stripe_sync_ticket(), '00000000-0000-4000-8000-0000000e2a01',
  jsonb_build_object('id', 'sub_y2', 'customer', 'cus_y2', 'status', 'past_due',
                     'created', now() - interval '40 days', 'current_period_end', now() + interval '24 days'));
select ok(not public.has_active_access('00000000-0000-4000-8000-0000000e2a01'),
  'Une lecture sans facture garde la dernière période payée connue');

-- ================================================================ ce qu'on en dit
select pg_temp.comme('00000000-0000-4000-8000-0000000e2a01');
select pg_temp.lu('past_due', 24, -6);
select is((public.access_state() ->> 'grace_ends_at')::timestamptz, now() + interval '1 day',
  'En retard : la date où l''accès se fermera');
select pg_temp.lu('canceled', 24, -6);
select is(public.access_state() ->> 'current_period_end', null,
  'Résilié sur une période impayée : aucune date d''accès n''est promise');
select pg_temp.lu('canceled', 10, 10);
select is((public.access_state() ->> 'current_period_end')::timestamptz, now() + interval '10 days',
  'Résilié sur une période payée : sa vraie fin');
select is(public.access_state() ->> 'expiry_behavior', 'read_only',
  'Les applications installées lisent toujours la valeur qu''elles connaissent');

-- ==================================================================== les alertes
select pg_temp.lu('active', 20, 20, true);
select is(
  (select count(*)::int from public.billing_alerts
    where kind = 'refunded_running' and stripe_reference = 'sub_y2' and resolved_at is null),
  1, 'Remboursé et toujours en cours : l''équipe est prévenue');
select pg_temp.lu('canceled', 20, 20, true);
select is(
  (select count(*)::int from public.billing_alerts
    where kind = 'refunded_running' and stripe_reference = 'sub_y2' and resolved_at is null),
  0, 'L''alerte se ferme avec le contrat');

-- ============================================================== le rapprochement
select pg_temp.lu('active', 20, 20);
select ok('sub_y2' not in (select public.stripe_subscriptions_to_check(200)), 'Lu à l''instant : rien à relire');
update public.stripe_subscriptions set checked_at = now() - interval '21 hours'
 where stripe_subscription_id = 'sub_y2';
select ok('sub_y2' in (select public.stripe_subscriptions_to_check(200)), 'Lu hier : à relire');
update public.stripe_subscriptions set checked_at = now() - interval '2 hours', current_period_end = now() - interval '1 hour'
 where stripe_subscription_id = 'sub_y2';
select ok('sub_y2' in (select public.stripe_subscriptions_to_check(200)), 'Échéance passée : à relire sans attendre');
select pg_temp.lu('canceled', -5, -5);
update public.stripe_subscriptions set checked_at = null where stripe_subscription_id = 'sub_y2';
select ok('sub_y2' not in (select public.stripe_subscriptions_to_check(200)), 'Terminé : plus jamais relu');

-- ====================================================== fermé : ce qui se ferme
set local role authenticated;
select is((select count(*)::int from public.exercises), 0, 'Les exercices ne se lisent plus');
select is((select count(*)::int from public.texts), 0, 'Ni les textes');
select is((select count(*)::int from public.lessons), 0, 'Ni les leçons');
select throws_ok($$select public.resource_detail('text', 'y2-texte')$$, 'OL020', null, 'La fiche est refusée');
select throws_ok($$select public.resource_pages('text', '00000000-0000-4000-8000-0000000e2d01')$$,
  'OL020', null, 'Les pages aussi');
select throws_ok($$select * from public.child_library('00000000-0000-4000-8000-0000000e2c01')$$,
  'OL020', null, 'La bibliothèque aussi');
select throws_ok(
  $$select public.record_reading_progress('00000000-0000-4000-8000-0000000e2c01', 'text',
      '00000000-0000-4000-8000-0000000e2d01', 1)$$,
  'OL020', null, 'Et aucune page ne se note');
select throws_ok($$select public.practice_session_view('00000000-0000-4000-8000-0000000e2f02')$$,
  'OL020', null, 'Une série en cours ne donne plus ses questions');

-- ====================================================== fermé : ce qui reste
select is(
  jsonb_array_length(public.practice_session_view('00000000-0000-4000-8000-0000000e2f01') -> 'items'), 1,
  'Une série terminée montre la question répondue, et elle seule');
select lives_ok($$select public.child_metrics('00000000-0000-4000-8000-0000000e2c01')$$, 'Les progrès restent');
select lives_ok($$select public.child_to_review('00000000-0000-4000-8000-0000000e2c01')$$, 'Le suivi aussi');
select lives_ok($$select public.daily_exercise('00000000-0000-4000-8000-0000000e2c01')$$,
  'L''accueil des applications installées se charge');
select lives_ok($$select * from public.resume_reading('00000000-0000-4000-8000-0000000e2c01')$$,
  'Jusqu''au bout');
select is((select count(*)::int from public.children), 1, 'Le profil de l''enfant est là');
select is((select count(*)::int from public.attempt_sessions), 2, 'Et ses séries');

-- L'équipe travaille sans abonnement.
select pg_temp.comme('00000000-0000-4000-8000-0000000e2a02');
select ok(exists (select 1 from public.exercises), 'L''équipe lit les exercices');
select lives_ok($$select public.resource_detail('text', 'y2-texte')$$, 'Et ouvre une fiche');

-- ================================================================= et se rouvre
set local role postgres;
select pg_temp.lu('active', 20, 20);
select pg_temp.comme('00000000-0000-4000-8000-0000000e2a01');
set local role authenticated;
select is((select count(*)::int from public.exercises where id::text like '%e2e0_'), 2, 'Payé : les exercices reviennent');
select is(public.resource_detail('text', 'y2-texte') ->> 'slug', 'y2-texte', 'La fiche aussi');
select ok(exists (select 1 from public.child_library('00000000-0000-4000-8000-0000000e2c01')), 'Et la bibliothèque');
select lives_ok($$select public.practice_session_view('00000000-0000-4000-8000-0000000e2f02')$$, 'La série reprend');

-- ================================================================ qui peut quoi
select throws_ok($$select public.stripe_subscriptions_to_check()$$, '42501', null,
  'La liste des contrats reste au serveur');
select throws_ok($$select public.subscription_opens_until(null)$$, '42501', null, 'La règle est interne');
set local role anon;
select throws_ok($$select public.my_access_is_open()$$, '42501', null, 'Un visiteur n''a pas d''accès à demander');

select * from finish();
rollback;
