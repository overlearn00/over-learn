-- ESPACE PROFESSEUR : les réglages et les textes de la MAQUETTE (design v1).
--
-- CE QUE CETTE MIGRATION NE FAIT PAS. Elle ne crée aucune table de tuteur,
-- aucune réservation, aucun créneau, aucun versement. Le tutorat reste une
-- fonction de la V2 : réservation, visioconférence, Stripe Connect, vérification
-- des profils. Rien de tout cela n'est décidé.
--
-- CE QU'ELLE FAIT, et pourquoi maintenant. Aïda a maquetté deux écrans du
-- futur espace professeur. Les construire tout de suite en composants partagés
-- coûte peu et rapporte deux choses :
--   1. la charte est éprouvée sur un troisième registre (après l'élève et le
--      parent) : si une brique manque, on le voit aujourd'hui et pas dans six
--      mois ;
--   2. les montants affichés ne partent pas en dur dans du code. Ce sont des
--      décisions d'affaires — ce que touche un professeur par heure — et elles
--      ne sont PAS confirmées. Elles vivent donc en réglages dès le premier
--      pixel, et personne n'aura à les chercher dans le JSX le jour où elles
--      changent.
--
-- Les montants sont en CENTIMES. Un prix n'est jamais un flottant : 15,00 €
-- s'écrit 1500, et l'affichage passe par `Intl` avec la locale.

insert into public.app_settings (key, value, description, editor) values
  ('tutor_rate_individual_cents', '1500',
   'Ce que perçoit un professeur pour une heure de cours individuel, en centimes. NON CONFIRMÉ : montant de travail, affiché sur la maquette de l''espace professeur.',
   '{"kind":"int","min":500,"max":20000,"group":"tuteurs"}'),

  ('tutor_rate_group2_cents', '2100',
   'Ce que perçoit un professeur pour une heure de cours collectif à deux élèves, en centimes. NON CONFIRMÉ, comme le tarif individuel.',
   '{"kind":"int","min":500,"max":20000,"group":"tuteurs"}')
on conflict (key) do nothing;

-- ============================================ textes de l'espace professeur
--
-- Ils entrent en base comme tous les autres : un écran de maquette qui écrirait
-- ses libellés dans le code serait à reprendre entièrement le jour où l'espace
-- professeur devient un vrai parcours. Et Aïda doit pouvoir les relire
-- maintenant, pendant qu'ils sont provisoires.
--
-- LE TON : vouvoiement. Un professeur n'est ni un élève ni un parent, mais il
-- est du côté des adultes — « vous percevez 15 € / h », pas « tu perçois ».
insert into public.ui_strings (key, lang, value, context) values
  ('tutor.space', 'fr', 'Espace professeur', 'Sur-titre de l''accueil du professeur'),
  ('tutor.space', 'en', 'Tutor space', 'Eyebrow of the tutor home'),
  ('tutor.hello', 'fr', 'Bonjour {name}', 'Salutation du professeur'),
  ('tutor.hello', 'en', 'Hello {name}', 'Tutor greeting'),

  ('tutor.week.lessons', 'fr', '{count} cours cette semaine', 'Pastille or du nombre de cours'),
  ('tutor.week.lessons', 'en', '{count} lessons this week', 'Gold chip, lesson count'),
  ('tutor.week.lessons.one', 'fr', '1 cours cette semaine', 'Pastille or, un seul cours'),
  ('tutor.week.lessons.one', 'en', '1 lesson this week', 'Gold chip, a single lesson'),

  ('tutor.revenue.title', 'fr', 'Revenus du mois', 'Titre de la carte de revenus'),
  ('tutor.revenue.title', 'en', 'This month''s earnings', 'Earnings card title'),
  ('tutor.revenue.meta', 'fr', '{hours} heures données · versement via Stripe',
   'Détail sous le montant'),
  ('tutor.revenue.meta', 'en', '{hours} hours taught · paid out via Stripe',
   'Detail under the amount'),
  ('tutor.revenue.meta.one', 'fr', '1 heure donnée · versement via Stripe',
   'Détail sous le montant, une seule heure'),
  ('tutor.revenue.meta.one', 'en', '1 hour taught · paid out via Stripe',
   'Detail under the amount, a single hour'),

  ('tutor.next.eyebrow', 'fr', 'Prochain cours · {when}', 'Sur-titre de la carte du prochain cours'),
  ('tutor.next.eyebrow', 'en', 'Next lesson · {when}', 'Eyebrow of the next lesson card'),
  ('tutor.next.title', 'fr', '{subject} · {level} · {kind}', 'Titre du prochain cours'),
  ('tutor.next.title', 'en', '{subject} · {level} · {kind}', 'Next lesson title'),
  ('tutor.next.with', 'fr', 'Avec {name}', 'Élève du prochain cours'),
  ('tutor.next.with', 'en', 'With {name}', 'Pupil of the next lesson'),
  ('tutor.next.join', 'fr', 'Rejoindre la visio', 'Action principale du prochain cours'),
  ('tutor.next.join', 'en', 'Join the video call', 'Primary action of the next lesson'),
  ('tutor.next.student', 'fr', 'Fiche élève', 'Action secondaire du prochain cours'),
  ('tutor.next.student', 'en', 'Pupil sheet', 'Secondary action of the next lesson'),

  ('tutor.requests.title', 'fr', 'Demandes de réservation ({count})',
   'Titre de la section des demandes'),
  ('tutor.requests.title', 'en', 'Booking requests ({count})', 'Booking requests section title'),
  ('tutor.request.accept', 'fr', 'Accepter', 'Accepter une demande de réservation'),
  ('tutor.request.accept', 'en', 'Accept', 'Accept a booking request'),
  ('tutor.request.refuse', 'fr', 'Refuser', 'Refuser une demande de réservation'),
  ('tutor.request.refuse', 'en', 'Refuse', 'Refuse a booking request'),

  ('tutor.urgent.title', 'fr', 'Remplacement urgent', 'Carte de remplacement'),
  ('tutor.urgent.title', 'en', 'Urgent replacement', 'Replacement card'),
  ('tutor.urgent.available', 'fr', 'Je suis disponible', 'Se proposer pour un remplacement'),
  ('tutor.urgent.available', 'en', 'I am available', 'Offer to cover a replacement'),

  ('tutor.tab.home', 'fr', 'Accueil', 'Onglet de l''espace professeur'),
  ('tutor.tab.home', 'en', 'Home', 'Tutor space tab'),
  ('tutor.tab.agenda', 'fr', 'Agenda', 'Onglet de l''espace professeur'),
  ('tutor.tab.agenda', 'en', 'Schedule', 'Tutor space tab'),
  ('tutor.tab.students', 'fr', 'Élèves', 'Onglet de l''espace professeur'),
  ('tutor.tab.students', 'en', 'Pupils', 'Tutor space tab'),
  ('tutor.tab.revenue', 'fr', 'Revenus', 'Onglet de l''espace professeur'),
  ('tutor.tab.revenue', 'en', 'Earnings', 'Tutor space tab'),
  ('tutor.tabs.label', 'fr', 'Navigation du professeur',
   'Nom de la barre d''onglets pour les lecteurs d''écran'),
  ('tutor.tabs.label', 'en', 'Tutor navigation', 'Tab bar name for screen readers'),

  ('tutor.availability.title', 'fr', 'Mes disponibilités', 'Titre de l''écran des créneaux'),
  ('tutor.availability.title', 'en', 'My availability', 'Availability screen title'),
  ('tutor.availability.week', 'fr', 'Semaine du {date}', 'Semaine affichée'),
  ('tutor.availability.week', 'en', 'Week of {date}', 'Week shown'),
  ('tutor.availability.days', 'fr', 'Jour de la semaine',
   'Nom du sélecteur de jour pour les lecteurs d''écran'),
  ('tutor.availability.days', 'en', 'Day of the week', 'Day selector name for screen readers'),
  ('tutor.availability.slots', 'fr', '{day} : créneaux', 'Titre de la liste de créneaux'),
  ('tutor.availability.slots', 'en', '{day}: time slots', 'Time slot list title'),
  ('tutor.slot.available', 'fr', 'Disponible', 'État d''un créneau'),
  ('tutor.slot.available', 'en', 'Available', 'Time slot state'),
  ('tutor.slot.unavailable', 'fr', 'Indisponible', 'État d''un créneau'),
  ('tutor.slot.unavailable', 'en', 'Unavailable', 'Time slot state'),
  ('tutor.slot.booked', 'fr', 'Réservé', 'État d''un créneau, non modifiable'),
  ('tutor.slot.booked', 'en', 'Booked', 'Time slot state, not changeable'),
  ('tutor.slot.range', 'fr', '{start} – {end}', 'Plage horaire d''un créneau'),
  ('tutor.slot.range', 'en', '{start} – {end}', 'Time range of a slot'),

  ('tutor.kinds.title', 'fr', 'Types de cours proposés', 'Titre de la liste des types de cours'),
  ('tutor.kinds.title', 'en', 'Lesson types offered', 'Lesson type list title'),
  ('tutor.kind.individual', 'fr', 'Individuel · vous percevez {rate} / h',
   'Type de cours et rémunération'),
  ('tutor.kind.individual', 'en', 'One to one · you receive {rate} / h',
   'Lesson type and pay'),
  ('tutor.kind.group2', 'fr', 'Collectif, 2 élèves · vous percevez {rate} / h',
   'Type de cours et rémunération'),
  ('tutor.kind.group2', 'en', 'Group of 2 · you receive {rate} / h', 'Lesson type and pay'),

  ('tutor.subjects.title', 'fr', 'Matières', 'Titre de la liste des matières'),
  ('tutor.subjects.title', 'en', 'Subjects', 'Subject list title'),
  ('tutor.save', 'fr', 'Enregistrer mes disponibilités', 'Action principale des créneaux'),
  ('tutor.save', 'en', 'Save my availability', 'Primary action of the availability screen'),

  -- Le bandeau de la page d'aperçu. Il n'existe que là, et il doit être
  -- impossible de confondre cet écran avec un parcours réel.
  ('tutor.preview.title', 'fr', 'Aperçu — espace professeur',
   'Titre de la page d''aperçu réservée au chantier'),
  ('tutor.preview.title', 'en', 'Preview — tutor space', 'Title of the dev-only preview page'),
  ('tutor.preview.note', 'fr',
   'Ces deux écrans sont des MAQUETTES construites avec les composants partagés. Rien n''est branché : aucune réservation, aucune visioconférence, aucun versement. Le tutorat est une fonction de la V2, et les montants affichés ne sont pas confirmés.',
   'Avertissement de la page d''aperçu'),
  ('tutor.preview.note', 'en',
   'These two screens are MOCK-UPS built from the shared components. Nothing is wired: no booking, no video call, no payout. Tutoring is a V2 feature, and the amounts shown are not confirmed.',
   'Preview page warning')
on conflict (key, lang) do nothing;
