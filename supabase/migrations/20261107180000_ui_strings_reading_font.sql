-- Textes d'interface du choix de police de lecture (design v0).
--
-- Pourquoi ces clés existent : la police d'interface devient Lexend, et le
-- confort de lecture devient un CHOIX entre trois familles auto-hébergées.
-- Aucune police ne convient à tout le monde, et il n'existe pas de police qui
-- « soigne » la dyslexie — proposer, c'est honnête ; imposer, non. ADR 0034.
--
-- Les noms de familles sont des noms propres et ne se traduisent pas : ils sont
-- identiques en fr et en en. Ils passent quand même par ui_strings, parce que
-- l'écran ne doit avoir AUCUN texte en dur, et parce qu'Aïda doit pouvoir
-- renommer l'option si « OpenDyslexic » ne parle pas aux familles.

insert into public.ui_strings (key, lang, value, context) values
  ('reading.font', 'fr', 'Police de lecture', 'Réglage de confort de lecture'),
  ('reading.font', 'en', 'Reading typeface', 'Reading comfort setting'),

  ('reading.font.lexend', 'fr', 'Lexend', 'Nom de police (défaut)'),
  ('reading.font.lexend', 'en', 'Lexend', 'Typeface name (default)'),

  ('reading.font.atkinson', 'fr', 'Atkinson Hyperlegible', 'Nom de police'),
  ('reading.font.atkinson', 'en', 'Atkinson Hyperlegible', 'Typeface name'),

  ('reading.font.opendyslexic', 'fr', 'OpenDyslexic', 'Nom de police'),
  ('reading.font.opendyslexic', 'en', 'OpenDyslexic', 'Typeface name')
on conflict (key, lang) do nothing;
