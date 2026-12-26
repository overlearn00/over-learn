-- =============================================================================
-- ADMINISTRATION NATIVE, LOT A5 : SUIVI ET SYSTÈME
--
-- Six textes, pour l'iPhone et Android. Tout le reste du lot reprend les textes
-- du site.
--
-- UNE APPLICATION INSTALLÉE NE SE MET PAS À JOUR AVEC LE SITE : le journal peut
-- porter une action qu'elle ne connaît pas, et elle peut avoir été construite
-- sans l'adresse du site. Le site, lui, n'a ni l'un ni l'autre de ces cas.
--
-- « NON VÉRIFIÉ » N'EST PAS « NON SYNCHRONISÉ ». L'état Stripe vient d'un appel
-- qui peut échouer : dire « Synchronisée » serait faux, et « Non synchronisée »
-- ferait relancer un alignement pour rien.
--
-- `on conflict do nothing` : une phrase déjà corrigée par Aïda n'est jamais
-- écrasée par une migration.
-- =============================================================================

insert into public.ui_strings (key, lang, value, context)
values
  ('admin.journal.action.unknown', 'fr',
   'Autre action',
   'Applications iPhone et Android, journal et tableau de bord : une action que cette version de l''application ne connaît pas encore'),
  ('admin.journal.action.unknown', 'en',
   'Other action',
   'iPhone and Android apps, log and dashboard: an action this version of the app does not know yet'),

  ('admin.legal.publish.unsaved', 'fr',
   'Enregistrez ou annulez vos modifications avant de publier : c''est la version enregistrée qui part en ligne.',
   'Applications iPhone et Android, sous l''avertissement de publication, tant qu''une correction n''est pas enregistrée'),
  ('admin.legal.publish.unsaved', 'en',
   'Save or cancel your changes before publishing: the saved version is the one that goes live.',
   'iPhone and Android apps, below the publication warning, while a change is not saved'),

  ('admin.legal.publish.changed', 'fr',
   'Cette version a changé depuis que vous l''avez ouverte. Rien n''a été publié : relisez-la, puis recommencez.',
   'Applications iPhone et Android : un collègue a modifié la version entre la lecture et la publication'),
  ('admin.legal.publish.changed', 'en',
   'This version has changed since you opened it. Nothing was published: read it again, then start over.',
   'iPhone and Android apps: a colleague changed the version between reading and publishing'),

  ('admin.plans.state.unknown', 'fr',
   'État Stripe non vérifié',
   'Applications iPhone et Android, à la place de « Synchronisée » ou « Non synchronisée », quand le site n''a pas répondu'),
  ('admin.plans.state.unknown', 'en',
   'Stripe state not checked',
   'iPhone and Android apps, instead of the synced or unsynced state, when the site did not answer'),

  ('admin.plans.stripe.unverified', 'fr',
   'Formule enregistrée. Son état chez Stripe n''a pas pu être vérifié : actualisez la liste dans un moment.',
   'Applications iPhone et Android, après l''enregistrement d''une formule, quand le site n''a pas confirmé l''alignement'),
  ('admin.plans.stripe.unverified', 'en',
   'Plan saved. Its state in Stripe could not be checked: refresh the list in a moment.',
   'iPhone and Android apps, after a plan is saved, when the site did not confirm the alignment'),

  ('admin.siteAddress.missing', 'fr',
   'L''adresse du site manque dans cette version de l''application. Cette action se fait depuis l''administration du site.',
   'Applications iPhone et Android : remplace les boutons qui passent par le site (inviter, créer une famille de test, aligner une formule)'),
  ('admin.siteAddress.missing', 'en',
   'The address of the site is missing from this version of the app. Do this from the administration on the site.',
   'iPhone and Android apps: replaces the buttons that go through the site (invite, create a test family, align a plan)')
on conflict (key, lang) do nothing;
