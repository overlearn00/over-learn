-- ============================================================================
-- LES TEXTES DU JOURNAL ET DE L'HISTORIQUE.
--
-- Trois familles :
--   1. les gestes que le journal sait maintenant nommer — créer, enregistrer,
--      restaurer, et la recherche de famille qui ne trouve rien (n° 9, 10, 20) ;
--   2. l'auteur d'une révision et l'aperçu, sur l'écran d'historique (n° 12) ;
--   3. le refus d'une date de mise en ligne mal formée (n° 11).
--
-- Le ton suit la charte : on dit ce qui s'est passé, jamais « erreur ». Les
-- apostrophes sont droites, comme tout le corpus.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

-- ================================================= 1. les gestes du journal
-- Au PASSÉ et à la voix active : le journal raconte ce que quelqu'un a fait.
  ('admin.journal.action.content_created', 'fr', 'Contenu créé',
   'Journal : une ligne de contenu vient de naître'),
  ('admin.journal.action.content_created', 'en', 'Content created',
   'Journal: a content row has just been created'),

  ('admin.journal.action.content_saved', 'fr', 'Contenu enregistré',
   'Journal : un contenu a été modifié et enregistré'),
  ('admin.journal.action.content_saved', 'en', 'Content saved',
   'Journal: a content item was edited and saved'),

  ('admin.journal.action.content_restored', 'fr', 'Version restaurée',
   'Journal : une version d''avant a été remise en place'),
  ('admin.journal.action.content_restored', 'en', 'Version restored',
   'Journal: an earlier version was put back'),

-- L'adresse cherchée n'est PAS écrite : la ligne dit qu'une recherche a eu
-- lieu, pas ce qu'elle cherchait. Le libellé doit le laisser voir.
  ('admin.journal.action.family_search_without_result', 'fr', 'Recherche sans résultat',
   'Journal : une recherche de famille qui n''a trouvé aucun compte'),
  ('admin.journal.action.family_search_without_result', 'en', 'Search with no result',
   'Journal: a family lookup that found no account'),

  ('admin.journal.revision', 'fr', 'Version {n}',
   'Journal : le numéro de la version restaurée'),
  ('admin.journal.revision', 'en', 'Version {n}',
   'Journal: the number of the restored version'),

-- ============================================ 2. l'historique d'un contenu
  ('admin.history.author', 'fr', 'Par {who}',
   'Historique : qui a enregistré cette version'),
  ('admin.history.author', 'en', 'By {who}',
   'History: who saved this version'),

-- ================================================ 3. la date de mise en ligne
-- On ne dit pas « format invalide » : on dit quoi faire.
  ('admin.error.publishAt', 'fr',
   'La date de mise en ligne n''a pas été comprise. Choisissez un jour et une heure, ou laissez le champ vide.',
   'Erreur de saisie'),
  ('admin.error.publishAt', 'en',
   'The go-live date was not understood. Pick a day and a time, or leave the field empty.',
   'Input error');
