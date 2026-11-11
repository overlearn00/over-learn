-- ============================================================================
-- « À REVOIR » (recette du 11 novembre 2026, n° 13).
--
-- Deux phrases, et chacune a été pesée.
--
-- « À revoir » et non « Erreurs » : c'est une invitation à y retourner, pas un
-- bulletin. La charte interdit le rouge et le pourcentage sur l'écran d'un
-- enfant, et pour la même raison — « 42 % » n'apprend rien sur ce qu'il faut
-- travailler, seulement qu'on est mauvais.
--
-- Le chapeau dit POURQUOI une question est là, parce que sans cela l'enfant
-- croit qu'il s'est trompé aujourd'hui.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('progress.review.title', 'fr', 'À revoir',
   'Titre de la liste des questions qui ont résisté'),
  ('progress.review.title', 'en', 'Worth another look',
   'Heading of the list of questions that resisted'),

  ('progress.review.intro', 'fr',
   'Ces questions ne sont pas tombées du premier coup. Les refaire plus tard est une bonne idée.',
   'Chapeau de la liste « à revoir », côté enfant comme côté parent'),
  ('progress.review.intro', 'en',
   'These questions did not come right away. Doing them again later is a good idea.',
   'Intro of the review list, for child and parent alike');
