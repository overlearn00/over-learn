-- PHASE E — ESPACE PARENT : les textes des nouveaux écrans.
--
-- Cartes d'enfant du tableau de bord, contexte de l'écran du code parental,
-- sections des réglages, états vides illustrés. Aucun texte n'est écrit dans
-- le code : tout passe par `ui_strings`, donc par l'administration.
--
-- `on conflict do nothing` : un rejeu de migration n'écrase pas une correction
-- déjà faite depuis l'administration.

insert into public.ui_strings (key, lang, value, context) values
  -- ------------------------------------------------------ tableau de bord
  ('parent.overview.addChild', 'fr', 'Ajouter un enfant', 'Espace parent : action de l''état vide'),
  ('parent.overview.addChild', 'en', 'Add a child', 'Parent area: empty state action'),
  ('parent.overview.noChildren.title', 'fr', 'Aucun profil enfant pour l''instant',
   'Espace parent : titre de l''état vide'),
  ('parent.overview.noChildren.title', 'en', 'No child profile yet',
   'Parent area: empty state title'),
  ('parent.overview.lastActivity', 'fr', 'Dernière série : {date}',
   'Carte d''enfant : date de la dernière série'),
  ('parent.overview.lastActivity', 'en', 'Last series: {date}',
   'Child card: date of the last series'),
  ('parent.overview.noActivity', 'fr', 'Pas encore de série.',
   'Carte d''enfant : aucune série commencée'),
  ('parent.overview.noActivity', 'en', 'No series yet.',
   'Child card: no series started'),
  ('parent.overview.subject.none', 'fr', 'Pas encore commencé',
   'Carte d''enfant : matière sans question commencée'),
  ('parent.overview.subject.none', 'en', 'Not started yet',
   'Child card: subject with no question started'),
  ('parent.overview.badges', 'fr', 'Derniers badges', 'Carte d''enfant : badges récents'),
  ('parent.overview.badges', 'en', 'Latest badges', 'Child card: recent badges'),

  -- ------------------------------------------------------ code parental
  ('pin.gate.context.admin', 'fr', 'Vous ouvrez l''administration.',
   'Écran du code : destination'),
  ('pin.gate.context.admin', 'en', 'You are opening the admin area.',
   'PIN screen: destination'),
  ('pin.gate.context.parent', 'fr', 'Vous ouvrez l''espace parent.',
   'Écran du code : destination'),
  ('pin.gate.context.parent', 'en', 'You are opening the parent area.',
   'PIN screen: destination'),
  ('pin.gate.why.childMode', 'fr',
   'Le mode enfant a été ouvert sur cet appareil : le code confirme qu''un adulte est revenu.',
   'Écran du code : pourquoi il est demandé (mode enfant)'),
  ('pin.gate.why.childMode', 'en',
   'Child mode was opened on this device: the code confirms an adult is back.',
   'PIN screen: why it is asked (child mode)'),
  ('pin.gate.why.time', 'fr',
   'Le code est redemandé régulièrement, pour qu''un appareil posé sur la table redevienne fermé.',
   'Écran du code : pourquoi il est demandé (délai)'),
  ('pin.gate.why.time', 'en',
   'The code is asked again from time to time, so a device left on the table locks itself.',
   'PIN screen: why it is asked (time)'),
  ('pin.gate.backToChild', 'fr', 'Revenir au mode enfant',
   'Écran du code : lien pour l''enfant arrivé là par erreur'),
  ('pin.gate.backToChild', 'en', 'Back to child mode',
   'PIN screen: link for a child who landed here by mistake'),

  -- ------------------------------------------------------ réglages
  ('settings.section.security', 'fr', 'Sécurité', 'Réglages : section'),
  ('settings.section.security', 'en', 'Security', 'Settings: section'),
  ('settings.section.danger', 'fr', 'Zone sensible', 'Réglages : section de la suppression'),
  ('settings.section.danger', 'en', 'Danger zone', 'Settings: account deletion section'),

  -- ------------------------------------------------------ états vides
  ('notifications.empty.title', 'fr', 'Aucun message pour l''instant',
   'Messages : titre de l''état vide'),
  ('notifications.empty.title', 'en', 'No messages yet', 'Messages: empty state title'),
  ('progress.parent.empty.title', 'fr', 'Pas encore d''activité',
   'Progression côté parent : titre de l''état vide'),
  ('progress.parent.empty.title', 'en', 'No activity yet',
   'Parent progress: empty state title')
on conflict (key, lang) do nothing;
