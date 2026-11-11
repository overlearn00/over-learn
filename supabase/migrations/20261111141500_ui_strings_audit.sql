-- ============================================================================
-- LES TEXTES DE L'AUDIT DE LA PR 26.
--
-- Deux phrases : le refus de la base quand on tente de changer le type d'un
-- exercice qui a servi, et l'avertissement de l'aperçu d'import quand une mise
-- à jour touchera du contenu DÉJÀ EN LIGNE.
--
-- Le ton suit la charte : on dit ce qui empêche, et jamais « erreur ».
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

-- Le motif est dit en entier : « déjà publié ou déjà tenté » répond d'avance à
-- la question « pourquoi, il est pourtant en brouillon ? ».
  ('error.OL066', 'fr',
   'Le type de cet exercice ne peut plus changer : il a déjà été publié ou des élèves y ont déjà répondu. Créez un nouvel exercice et archivez celui-ci.',
   'Refus de la base'),
  ('error.OL066', 'en',
   'This exercise''s type can no longer change: it has been published, or pupils have already answered it. Create a new exercise and archive this one.',
   'Database refusal'),

-- L'aperçu doit le dire AVANT le clic : une mise à jour part en ligne tout de
-- suite, sans repasser par une relecture.
  ('admin.import.publishedWarning', 'fr',
   '{count, plural, one {# contenu publié sera modifié en ligne} other {# contenus publiés seront modifiés en ligne}}.',
   'Avertissement de l''aperçu d''import, avant une mise à jour'),
  ('admin.import.publishedWarning', 'en',
   '{count, plural, one {# published item will be changed live} other {# published items will be changed live}}.',
   'Import preview warning, before an update');
