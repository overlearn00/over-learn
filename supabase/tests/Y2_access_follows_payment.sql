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
        '{"fr":"Un texte"}', '{"fr":"Un corps de texte."}', 'published'),
       ('00000000-0000-4000-8000-0000000e2d03', 'y2-suivant', 'francais', 'ce2', 'y2',
        '{"fr":"Le texte suivant"}', '{"fr":"Un corps de texte."}', 'published'),
       ('00000000-0000-4000-8000-0000000e2d04', 'y2-ailleurs', 'francais', 'ce2', 'y2',
        '{"fr":"Un autre texte"}', '{"fr":"Un corps de texte."}', 'published');
insert into public.lessons (id, slug, subject_code, level_code, title, content, status)
values ('00000000-0000-4000-8000-0000000e2d02', 'y2-lecon', 'maths', 'ce2', '{"fr":"Une leçon"}',
        '{"fr":{"summary":"Résumé.","sections":[{"heading":"Notion","body":"Un corps.","kind":"notion"}]}}',
        'published');
insert into public.exercises (id, type, subject_code, level_code, content, correct_choice_id, status)
select e.id::uuid, 'reformulation', 'francais', 'ce2',
       '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],"explanation":"Parce que a."}}',
       'a', 'published'
  from (values ('00000000-0000-4000-8000-0000000e2e01'), ('00000000-0000-4000-8000-0000000e2e02')) as e (id);

-- Deux questions sur un texte, les premières de leur série.
insert into public.exercises (id, type, subject_code, level_code, text_id, content, correct_choice_id, status, created_at)
select e.id::uuid, 'comprehension', 'francais', 'ce2', e.text_id::uuid,
       '{"fr":{"prompt":"Question.","choices":[{"id":"a","label":"Bonne"},{"id":"b","label":"Mauvaise"}],"explanation":"Parce que a."}}',
       'a', 'published', e.created_at::timestamptz
  from (values
    ('00000000-0000-4000-8000-0000000e2e11', '00000000-0000-4000-8000-0000000e2d01', '2000-01-01'),
    ('00000000-0000-4000-8000-0000000e2e12', '00000000-0000-4000-8000-0000000e2d03', '2000-01-02')
  ) as e (id, text_id, created_at);

-- Une série terminée, avec une réponse ; une série en cours.
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at, ended_at)
values
  ('00000000-0000-4000-8000-0000000e2f01', '00000000-0000-4000-8000-0000000e2c01', 'practice',
   'francais', 'ce2', now() - interval '2 days', now() - interval '47 hours'),
  ('00000000-0000-4000-8000-0000000e2f02', '00000000-0000-4000-8000-0000000e2c01', 'practice',
   'francais', 'ce2', now() - interval '5 hours', null);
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
-- Seuls les contrats de ce test comptent ici.
update public.stripe_subscriptions set tried_at = now(), checked_at = now() where stripe_subscription_id <> 'sub_y2';
create function pg_temp.essaye(p_ago interval, p_read boolean default true, p_id text default 'sub_y2')
returns void language sql as $fn$
  update public.stripe_subscriptions
     set tried_at = now() - p_ago,
         checked_at = now() - p_ago - case when p_read then interval '0' else interval '1 day' end
   where stripe_subscription_id = p_id;
$fn$;

select pg_temp.lu('active', 20, 20);
select is_empty($$select public.claim_stripe_checks(50)$$, 'Lu à l''instant : rien à relire');
select pg_temp.essaye('21 hours');
select results_eq($$select public.claim_stripe_checks(50)$$, $$values ('sub_y2')$$, 'Lu hier : à relire');
select is_empty($$select public.claim_stripe_checks(50)$$, 'L''essai est noté, même sans réponse');
select pg_temp.essaye('2 hours', false);
select results_eq($$select public.claim_stripe_checks(50)$$, $$values ('sub_y2')$$, 'Un essai raté est repris dans l''heure');
select pg_temp.lu('active', -1, -1);
select pg_temp.essaye('2 hours');
select results_eq($$select public.claim_stripe_checks(50)$$, $$values ('sub_y2')$$, 'Échéance passée : à relire sans attendre');
select pg_temp.lu('canceled', -5, -5);
update public.stripe_subscriptions set tried_at = null where stripe_subscription_id = 'sub_y2';
select is_empty($$select public.claim_stripe_checks(50)$$, 'Terminé : plus jamais relu');

-- L'ordre : l'échéance proche, puis les autres, puis les essais ratés.
select pg_temp.lu('active', 20, 20);
insert into public.stripe_subscriptions (stripe_subscription_id, parent_id, stripe_status, current_period_end, paid_until)
values ('sub_y2_rate', '00000000-0000-4000-8000-0000000e2a02', 'active', now() - interval '2 days', now()),
       ('sub_y2_proche', '00000000-0000-4000-8000-0000000e2a02', 'active', now() + interval '3 hours', now());
select pg_temp.essaye('30 hours');
select pg_temp.essaye('40 hours', false, 'sub_y2_rate');
select pg_temp.essaye('21 hours', true, 'sub_y2_proche');
create temp table ordre (rang serial, id text);
insert into ordre (id) select public.claim_stripe_checks(1);
insert into ordre (id) select public.claim_stripe_checks(1);
insert into ordre (id) select public.claim_stripe_checks(1);
select is(
  (select array_agg(id order by rang) from ordre),
  array['sub_y2_proche', 'sub_y2', 'sub_y2_rate'], 'L''échéance proche passe d''abord, un essai raté en dernier');

select public.report_missing_subscription('sub_y2_rate');
select is(
  (select count(*)::int from public.billing_alerts
    where kind = 'missing_subscription' and stripe_reference = 'sub_y2_rate' and resolved_at is null),
  1, 'Inconnu de Stripe : l''équipe est prévenue');
select is(
  (select stripe_status from public.stripe_subscriptions where stripe_subscription_id = 'sub_y2_rate'),
  'active', 'Et rien ne change pour la famille');
delete from public.stripe_subscriptions where stripe_subscription_id like 'sub_y2\_%';

-- Une famille qui ouvre son écran : relue, mais pas à chaque fois.
select pg_temp.essaye('9 minutes');
select is_empty(
  $$select public.claim_parent_checks('00000000-0000-4000-8000-0000000e2a01')$$, 'Lu il y a neuf minutes : pas encore');
select pg_temp.essaye('11 minutes');
select results_eq(
  $$select public.claim_parent_checks('00000000-0000-4000-8000-0000000e2a01')$$, $$values ('sub_y2')$$,
  'Son contrat est relu quand elle ouvre l''écran');
select is_empty(
  $$select public.claim_parent_checks('00000000-0000-4000-8000-0000000e2a01')$$,
  'Et l''essai est noté');

-- Le bouton « Vérifier » : une minute entre deux.
select ok(public.claim_billing_check('00000000-0000-4000-8000-0000000e2a01'), 'Une première vérification passe');
select ok(not public.claim_billing_check('00000000-0000-4000-8000-0000000e2a01'), 'Une seconde, aussitôt, attend');
update public.stripe_customers set check_asked_at = now() - interval '50 seconds'
 where parent_id = '00000000-0000-4000-8000-0000000e2a01';
select ok(not public.claim_billing_check('00000000-0000-4000-8000-0000000e2a01'), 'Cinquante secondes : trop tôt');
update public.stripe_customers set check_asked_at = now() - interval '70 seconds'
 where parent_id = '00000000-0000-4000-8000-0000000e2a01';
select ok(public.claim_billing_check('00000000-0000-4000-8000-0000000e2a01'), 'Une minute passée : elle passe');
select ok(public.claim_billing_check('00000000-0000-4000-8000-0000000e2a02'),
  'Une famille que Stripe ne connaît pas encore a la même règle');
select ok(not public.claim_billing_check('00000000-0000-4000-8000-0000000e2a02'), 'Dès la première fois');

-- ============================================ renouvellement jamais confirmé
select pg_temp.lu('active', -2, -2);
select is((public.access_state() ->> 'unconfirmed')::boolean, true, 'Échéance passée : le renouvellement est à confirmer');
select is((public.access_state() ->> 'unconfirmed_until')::timestamptz, now() + interval '5 days',
  'L''accès tient jusqu''à cette date');
select is(public.access_state() ->> 'current_period_end', null, 'Aucun renouvellement « prochain » à une date passée');
select pg_temp.lu('active', -8, -8);
select is(public.access_state() ->> 'status', 'incomplete', 'Fermé : l''état ne dit plus « actif »');
select is((public.access_state() ->> 'unconfirmed')::boolean, true, 'Et l''écran sait pourquoi');

-- ================================================= deux contrats, un seul payé
select pg_temp.lu('canceled', 10, 10);
select public.apply_stripe_subscription(
  public.stripe_sync_ticket(), '00000000-0000-4000-8000-0000000e2a01',
  jsonb_build_object('id', 'sub_y2b', 'customer', 'cus_y2', 'status', 'canceled', 'created', now(),
                     'current_period_end', now() + interval '30 days', 'paid_until', now() + interval '30 days',
                     'refunded', true));
select ok(public.has_active_access('00000000-0000-4000-8000-0000000e2a01'),
  'Le plus récent est remboursé, l''autre court encore : ouvert');
select is((public.access_state() ->> 'current_period_end')::timestamptz, now() + interval '10 days',
  'Jusqu''à la fin de la période payée');
select is((public.access_state() ->> 'refunded')::boolean, false, 'Et l''écran ne dit pas le contraire');
select pg_temp.lu('canceled', -1, -1);
select ok(not public.has_active_access('00000000-0000-4000-8000-0000000e2a01'), 'Puis fermé');
delete from public.stripe_subscriptions where stripe_subscription_id = 'sub_y2b';
select pg_temp.lu('canceled', -5, -5);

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

-- ============================================ finir la série commencée avant
select throws_ok(
  $$select public.record_attempt('00000000-0000-4000-8000-0000000e2f02', '00000000-0000-4000-8000-0000000e2e01', 'a')$$,
  'OL020', null, 'Une série vieille de cinq heures ne reprend pas');
set local role postgres;
insert into public.attempt_sessions (id, child_id, kind, subject_code, level_code, started_at)
values ('00000000-0000-4000-8000-0000000e2f03', '00000000-0000-4000-8000-0000000e2c01', 'practice',
        'francais', 'ce2', now() - interval '20 minutes');
set local role authenticated;
select lives_ok(
  $$select public.record_attempt('00000000-0000-4000-8000-0000000e2f03', '00000000-0000-4000-8000-0000000e2e01', 'a')$$,
  'La réponse envoyée pendant la fermeture est gardée');
select lives_ok($$select public.practice_session_view('00000000-0000-4000-8000-0000000e2f03')$$, 'La série se finit');
select lives_ok($$select public.resource_detail('text', 'y2-texte')$$, 'Avec le texte de la question en cours');
select lives_ok($$select public.resource_pages('text', '00000000-0000-4000-8000-0000000e2d01')$$, 'Et ses pages');
select throws_ok($$select public.resource_detail('text', 'y2-suivant')$$, 'OL020', null,
  'Le texte d''une question à venir attend');
select throws_ok($$select public.resource_detail('text', 'y2-ailleurs')$$, 'OL020', null,
  'Un texte hors de la série reste fermé');
select throws_ok($$select public.resource_pages('text', '00000000-0000-4000-8000-0000000e2d04')$$, 'OL020', null,
  'Ses pages aussi');
select public.record_attempt('00000000-0000-4000-8000-0000000e2f03', '00000000-0000-4000-8000-0000000e2e11', 'a');
select lives_ok($$select public.resource_detail('text', 'y2-suivant')$$, 'Question suivante : son texte s''ouvre');
select lives_ok($$select public.resource_detail('text', 'y2-texte')$$, 'Et le précédent se relit');
select throws_ok($$select public.resource_detail('lesson', 'y2-lecon')$$, 'OL020', null, 'Mais aucune leçon');
select throws_ok(
  $$select public.start_attempt_session('00000000-0000-4000-8000-0000000e2c01', 'practice')$$,
  'OL020', null, 'Et aucune autre série ne s''ouvre');
select lives_ok($$select public.end_attempt_session('00000000-0000-4000-8000-0000000e2f03')$$, 'Elle se termine');
select throws_ok($$select public.resource_detail('text', 'y2-texte')$$, 'OL020', null, 'Puis tout se referme');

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
select throws_ok($$select public.claim_stripe_checks()$$, '42501', null,
  'La liste des contrats reste au serveur');
select throws_ok($$select public.claim_billing_check('00000000-0000-4000-8000-0000000e2a01')$$, '42501', null,
  'La limite aussi');
select throws_ok($$select public.parent_opens_until(null)$$, '42501', null, 'La règle est interne');
set local role anon;
select throws_ok($$select public.my_access_is_open()$$, '42501', null, 'Un visiteur n''a pas d''accès à demander');

select * from finish();
rollback;
