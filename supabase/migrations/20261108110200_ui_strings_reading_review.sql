-- RELECTURE DE LA DESIGN V1 : textes de l'écran de lecture et des réglages.
--
-- Deux changements d'écran demandent des clés :
--
-- 1. TOURNER LA PAGE devient deux commandes discrètes dans l'en-tête, à côté du
--    compteur. Leurs glyphes passent par `ui_strings` comme « A+ » et « A− »
--    avant eux — ce n'est pas du zèle : en écriture arabe, le chevron doit
--    pointer dans l'autre sens, et une flèche écrite dans le JSX ne se
--    retournera jamais.
--
-- 2. LE CONFORT DE LECTURE QUITTE L'ÉCRAN DE LECTURE. La barre d'outils garde
--    les trois gestes de la maquette (écouter, A−/A+, police dys) ; l'interligne,
--    l'espacement des lettres et la vitesse de lecture s'en vont dans un écran
--    de réglages à l'enfant. Un panneau dépliable au milieu d'une page de
--    lecture prend la place du texte, qui est la seule chose qu'on vient y
--    chercher.

insert into public.ui_strings (key, lang, value, context) values
  ('reading.page.previous.glyph', 'fr', '‹', 'Chevron de page précédente'),
  ('reading.page.previous.glyph', 'en', '‹', 'Previous page chevron'),
  ('reading.page.next.glyph', 'fr', '›', 'Chevron de page suivante'),
  ('reading.page.next.glyph', 'en', '›', 'Next page chevron'),

  ('child.settings.title', 'fr', 'Mon confort de lecture', 'Titre de l''écran de réglages'),
  ('child.settings.title', 'en', 'My reading comfort', 'Settings screen title'),
  ('child.settings.menu', 'fr', 'Confort de lecture', 'Lien depuis l''accueil'),
  ('child.settings.menu', 'en', 'Reading comfort', 'Link from the home screen'),
  ('child.settings.intro', 'fr',
   'Ces réglages te suivent partout : sur un texte, sur une leçon, sur un exercice. Tu peux les changer quand tu veux.',
   'Explication de l''écran de réglages'),
  ('child.settings.intro', 'en',
   'These settings follow you everywhere: on a text, a lesson, an exercise. You can change them whenever you like.',
   'Settings screen explanation'),
  ('child.settings.sample', 'fr',
   'Samedi matin, Lina part faire les courses avec trente euros. Elle doit acheter de quoi préparer les repas de la semaine sans dépasser son budget.',
   'Texte d''exemple de l''écran de réglages'),
  ('child.settings.sample', 'en',
   'On Saturday morning, Lina goes shopping with thirty euros. She has to buy enough to cook for the week without going over budget.',
   'Sample text on the settings screen')
on conflict (key, lang) do nothing;
