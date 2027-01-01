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
