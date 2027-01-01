-- TEXTES DU DROIT D'ACCÈS (ADR 0099). Une phrase corrigée depuis l'administration n'est
-- jamais écrasée.
insert into public.ui_strings (key, lang, value, context) values
  ('billing.grace.until', 'fr', 'L''accès reste ouvert jusqu''au {date}, le temps de régler ce paiement.', 'Espace parent, abonnement : paiement en retard, délai en cours'),
  ('billing.grace.until', 'en', 'Access stays open until {date}, to give you time to settle this payment.', 'Parent area, subscription: overdue payment, grace period'),
  ('billing.overdue.closed', 'fr', 'Le dernier paiement n''est pas passé et l''accès est fermé. Mettez votre carte à jour pour le rouvrir.', 'Espace parent, abonnement : délai de paiement écoulé'),
  ('billing.overdue.closed', 'en', 'The last payment did not go through and access is closed. Update your card to reopen it.', 'Parent area, subscription: grace period over'),
  ('billing.refunded', 'fr', 'Votre dernier paiement a été remboursé : l''accès est fermé.', 'Espace parent, abonnement : remboursement total'),
  ('billing.refunded', 'en', 'Your last payment was refunded: access is closed.', 'Parent area, subscription: full refund'),
  ('billing.cancel.effect.refunded', 'fr', 'Votre abonnement s''arrêtera tout de suite, et plus rien ne sera prélevé.', 'Espace parent, abonnement : résilier après un remboursement total'),
  ('billing.cancel.effect.refunded', 'en', 'Your subscription will stop right away, and nothing more will be charged.', 'Parent area, subscription: cancel after a full refund'),
  ('billing.check.wait', 'fr', 'Une vérification vient d''être faite. Attendez une minute avant d''en demander une autre.', 'Espace parent, abonnement : « Vérifier » demandé trop tôt'),
  ('billing.check.wait', 'en', 'A check was just made. Wait a minute before asking for another one.', 'Parent area, subscription: check asked too soon'),
  ('billing.status.unconfirmed', 'fr', 'Renouvellement à confirmer', 'Espace parent, abonnement : échéance passée, sans réponse de Stripe'),
  ('billing.status.unconfirmed', 'en', 'Renewal to be confirmed', 'Parent area, subscription: due date passed, no answer from Stripe'),
  ('billing.renewal.waiting', 'fr', 'Votre renouvellement n''est pas encore confirmé par Stripe. L''accès reste ouvert jusqu''au {date}.', 'Espace parent, abonnement : renouvellement en attente'),
  ('billing.renewal.waiting', 'en', 'Stripe has not confirmed your renewal yet. Access stays open until {date}.', 'Parent area, subscription: renewal pending'),
  ('billing.renewal.closed', 'fr', 'Nous n''avons pas pu confirmer votre renouvellement auprès de Stripe, et l''accès est fermé. Demandez une vérification : si votre paiement est passé, il se rouvre aussitôt.', 'Espace parent, abonnement : renouvellement jamais confirmé'),
  ('billing.renewal.closed', 'en', 'We could not confirm your renewal with Stripe, and access is closed. Ask for a check: if your payment went through, it reopens right away.', 'Parent area, subscription: renewal never confirmed'),
  ('admin.billing.alert.missing_subscription', 'fr', 'Stripe ne connaît pas l''abonnement d''une famille : {reference}', 'Alerte de paiement'),
  ('admin.billing.alert.missing_subscription', 'en', 'Stripe does not know a family''s subscription: {reference}', 'Payment alert'),
  ('admin.billing.alert.refunded_running', 'fr', 'Un abonnement remboursé court toujours et sera prélevé de nouveau : {reference}', 'Alerte de paiement'),
  ('admin.billing.alert.refunded_running', 'en', 'A refunded subscription is still running and will be charged again: {reference}', 'Payment alert')
on conflict (key, lang) do nothing;

update public.ui_strings as u
   set value = v.new_value
  from (values
    ('error.OL020', 'fr', 'Un abonnement est nécessaire pour continuer les exercices.', 'Un abonnement est nécessaire pour continuer les exercices et les lectures.'),
    ('paywall.body', 'fr',
     'Les exercices sont en pause. Ce qui a déjà été appris reste visible : progression et badges ne bougent pas.',
     'Les exercices et les lectures sont en pause. Ce qui a déjà été appris reste visible : progression et badges ne bougent pas.'),
    ('error.OL020', 'en', 'A subscription is needed to carry on with the exercises.', 'A subscription is needed to carry on with the exercises and readings.'),
    ('paywall.body', 'en',
     'Exercises are paused. What has already been learned stays visible: progress and badges do not move.',
     'Exercises and readings are paused. What has already been learned stays visible: progress and badges do not move.')
  ) as v (key, lang, old_value, new_value)
 where u.key = v.key and u.lang = v.lang and u.value = v.old_value;
