-- ============================================================================
-- LA PAGE PUBLIQUE DE SUPPRESSION DE COMPTE, /suppression-compte.
--
-- Google Play exige, pour une application où l'on crée un compte, une adresse
-- web qui explique comment le supprimer, sans l'application. La suppression
-- elle-même existe déjà (`delete_account`, réglages de l'espace parent) : cette
-- migration n'apporte que les TEXTES de la page, aucune règle.
--
-- CHAQUE AFFIRMATION A ÉTÉ RELUE CONTRE LE SQL :
--   * effacé : la cascade de `auth.users` vers `parents`, puis vers `children`
--     et tout ce qui en dépend ;
--   * conservé : `account_deletion_events` (sans purge), `admin_audit_log`
--     (`family_viewed` porte l'identifiant du compte, purge à
--     `admin_audit_keep_days`), les journaux de l'hébergeur, les sauvegardes.
--
-- `on conflict (key, lang) do nothing` : la convention de la maison.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  -- Le lien et le titre
  ('deletion.page.link', 'fr',
   'Supprimer mon compte',
   'Lien du pied de page public, et titre du document'),
  ('deletion.page.link', 'en',
   'Delete my account',
   'Public footer link, and document title'),

  ('deletion.page.title', 'fr',
   'Supprimer un compte {app}',
   'Titre de page ; {app} est le nom du produit'),
  ('deletion.page.title', 'en',
   'Delete an {app} account',
   'Page title; {app} is the product name'),

  ('deletion.page.intro', 'fr',
   '{app} est une application d''entraînement scolaire. Cette page explique comment supprimer un compte et ce que deviennent les données. Tout se fait ici, sur le site : l''application mobile n''est pas nécessaire.',
   'Introduction ; {app} est le nom du produit'),
  ('deletion.page.intro', 'en',
   '{app} is a school practice application. This page explains how to delete an account and what happens to the data. Everything is done here, on the website: the mobile app is not needed.',
   'Introduction; {app} is the product name'),

  -- Les étapes. {section}, {word} et {button} reprennent les libellés de l'écran
  -- des réglages : corriger l'un corrige l'autre, la page ne peut pas mentir.
  ('deletion.page.steps.title', 'fr',
   'Les étapes',
   'Titre de section'),
  ('deletion.page.steps.title', 'en',
   'The steps',
   'Section title'),

  ('deletion.page.step.1.title', 'fr',
   'Connectez-vous sur le site',
   'Étape 1'),
  ('deletion.page.step.1.title', 'en',
   'Sign in on the website',
   'Step 1'),

  ('deletion.page.step.1.body', 'fr',
   'Utilisez l''adresse électronique et le mot de passe du compte parent. Le bouton ci-dessous vous amène ensuite aux réglages de l''espace parent.',
   'Étape 1, explication'),
  ('deletion.page.step.1.body', 'en',
   'Use the email address and password of the parent account. The button below then takes you to the parent area settings.',
   'Step 1, explanation'),

  ('deletion.page.step.2.title', 'fr',
   'Allez à « {section} »',
   'Étape 2 ; {section} est le titre de la section des réglages'),
  ('deletion.page.step.2.title', 'en',
   'Go to "{section}"',
   'Step 2; {section} is the title of the settings section'),

  ('deletion.page.step.2.body', 'fr',
   'C''est la dernière section, tout en bas des réglages.',
   'Étape 2, explication'),
  ('deletion.page.step.2.body', 'en',
   'It is the last section, at the very bottom of the settings.',
   'Step 2, explanation'),

  ('deletion.page.step.3.title', 'fr',
   'Confirmez votre choix',
   'Étape 3'),
  ('deletion.page.step.3.title', 'en',
   'Confirm your choice',
   'Step 3'),

  ('deletion.page.step.3.body', 'fr',
   'Cochez la case, recopiez le mot affiché en respectant les majuscules ({word} si votre compte est en français), puis saisissez votre code parental.',
   'Étape 3, explication ; {word} est le mot à recopier'),
  ('deletion.page.step.3.body', 'en',
   'Tick the box, copy the word shown, capitals included ({word} if your account is in English), then enter your parental code.',
   'Step 3, explanation; {word} is the word to copy'),

  ('deletion.page.step.4.title', 'fr',
   'Validez la suppression',
   'Étape 4'),
  ('deletion.page.step.4.title', 'en',
   'Validate the deletion',
   'Step 4'),

  ('deletion.page.step.4.body', 'fr',
   'Appuyez sur « {button} ». Votre connexion doit dater de moins de cinq minutes : au-delà, le site vous demande de vous reconnecter.',
   'Étape 4, explication ; {button} est le libellé du bouton des réglages'),
  ('deletion.page.step.4.body', 'en',
   'Press "{button}". You must have signed in less than five minutes ago: after that, the website asks you to sign in again.',
   'Step 4, explanation; {button} is the label of the settings button'),

  ('deletion.page.cta', 'fr',
   'Me connecter pour supprimer',
   'Bouton principal, mène à la connexion puis aux réglages'),
  ('deletion.page.cta', 'en',
   'Sign in to delete',
   'Main button, leads to sign-in then to the settings'),

  -- L'abonnement : delete_account efface notre ligne, il n'appelle pas Stripe.
  ('deletion.page.billing.body', 'fr',
   'Vous payez un abonnement ? Résiliez-le d''abord : supprimer le compte ne l''arrête pas. Stripe, qui encaisse les paiements, garde ses propres factures.',
   'Avertissement sur l''abonnement'),
  ('deletion.page.billing.body', 'en',
   'Do you pay for a subscription? Cancel it first: deleting the account does not stop it. Stripe, which collects the payments, keeps its own invoices.',
   'Subscription warning'),

  -- Ce qui part
  ('deletion.page.erased.title', 'fr',
   'Ce qui est effacé',
   'Titre de section'),
  ('deletion.page.erased.title', 'en',
   'What is erased',
   'Section title'),

  ('deletion.page.erased.intro', 'fr',
   'La suppression est immédiate et définitive. Nous ne pouvons pas rétablir un compte supprimé.',
   'Introduction de la liste'),
  ('deletion.page.erased.intro', 'en',
   'Deletion is immediate and permanent. We cannot restore a deleted account.',
   'List introduction'),

  ('deletion.page.erased.1', 'fr',
   'Le compte parent : adresse électronique, mot de passe, nom affiché, langue et consentements.',
   'Donnée effacée'),
  ('deletion.page.erased.1', 'en',
   'The parent account: email address, password, display name, language and consents.',
   'Erased data'),

  ('deletion.page.erased.2', 'fr',
   'Les profils de vos enfants : prénom, niveau scolaire, avatar et préférences de lecture.',
   'Donnée effacée'),
  ('deletion.page.erased.2', 'en',
   'Your children''s profiles: first name, school level, avatar and reading preferences.',
   'Erased data'),

  ('deletion.page.erased.3', 'fr',
   'Leur progression : réponses aux exercices, lectures, séries, badges et messages.',
   'Donnée effacée'),
  ('deletion.page.erased.3', 'en',
   'Their progress: exercise answers, readings, streaks, badges and messages.',
   'Erased data'),

  -- Ce qui reste. La durée d'un an est celle du réglage admin_audit_keep_days
  -- (365), les quatre semaines celles de docs/sauvegarde.md : les changer
  -- oblige à corriger ces textes, depuis l'administration.
  ('deletion.page.kept.title', 'fr',
   'Ce qui peut rester',
   'Titre de section'),
  ('deletion.page.kept.title', 'en',
   'What may remain',
   'Section title'),

  ('deletion.page.kept.1', 'fr',
   'Un décompte anonyme : la date, le nombre de profils enfants, et si la suppression vient de vous ou de notre équipe. Il ne contient ni nom, ni adresse, ni identifiant, et il est gardé sans limite de durée.',
   'Donnée conservée : account_deletion_events'),
  ('deletion.page.kept.1', 'en',
   'An anonymous count: the date, the number of child profiles, and whether you or our team made the deletion. It holds no name, address or identifier, and is kept with no time limit.',
   'Retained data: account_deletion_events'),

  ('deletion.page.kept.2', 'fr',
   'Notre journal interne : si notre équipe a consulté votre dossier, la date et un identifiant technique du compte restent un an, sans nom ni adresse.',
   'Donnée conservée : admin_audit_log, réglage admin_audit_keep_days'),
  ('deletion.page.kept.2', 'en',
   'Our internal log: if our team looked up your file, the date and a technical account identifier remain for one year, with no name or address.',
   'Retained data: admin_audit_log, setting admin_audit_keep_days'),

  ('deletion.page.kept.3', 'fr',
   'Les journaux de sécurité de notre hébergeur, Supabase : ils peuvent garder une trace technique de vos connexions.',
   'Donnée conservée : journaux d''authentification de Supabase'),
  ('deletion.page.kept.3', 'en',
   'The security logs of our hosting provider, Supabase: they may keep a technical record of your sign-ins.',
   'Retained data: Supabase authentication logs'),

  ('deletion.page.kept.4', 'fr',
   'Les copies de sauvegarde de la base : si une copie a été faite avant la suppression, vos données y restent jusqu''à son effacement, au bout de quatre semaines environ.',
   'Donnée conservée : docs/sauvegarde.md, quatre hebdomadaires'),
  ('deletion.page.kept.4', 'en',
   'Database backup copies: if a copy was made before the deletion, your data stays in it until that copy is erased, after about four weeks.',
   'Retained data: docs/sauvegarde.md, four weekly copies'),

  -- Quand la connexion ne passe plus
  ('deletion.page.help.title', 'fr',
   'Vous n''arrivez plus à vous connecter ?',
   'Titre de section'),
  ('deletion.page.help.title', 'en',
   'Can you no longer sign in?',
   'Section title'),

  ('deletion.page.help.password', 'fr',
   'Demandez un nouveau mot de passe : un lien est envoyé à l''adresse électronique du compte. Reprenez ensuite les étapes ci-dessus.',
   'Aide, mot de passe oublié'),
  ('deletion.page.help.password', 'en',
   'Ask for a new password: a link is sent to the email address of the account. Then follow the steps above.',
   'Help, forgotten password'),

  ('deletion.page.help.pin', 'fr',
   'Si vous avez oublié le code parental, vous pouvez en choisir un nouveau depuis les réglages. Si le compte n''a jamais été terminé, le site vous demande d''abord d''accepter les conditions et de choisir ce code.',
   'Aide, code parental'),
  ('deletion.page.help.pin', 'en',
   'If you have forgotten the parental code, you can choose a new one from the settings. If the account was never completed, the website first asks you to accept the terms and choose this code.',
   'Help, parental code')

on conflict (key, lang) do nothing;
