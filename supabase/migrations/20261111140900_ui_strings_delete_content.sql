-- ============================================================================
-- LES TEXTES DE LA SUPPRESSION (recette du 11 novembre 2026, n° 18).
--
-- Rien ne se supprimait, jamais : un brouillon créé par erreur restait là, et
-- la seule issue était d'archiver, c'est-à-dire de garder en cachant. Ce qui
-- n'a servi à personne peut maintenant partir — et le dire demande quatre
-- phrases.
--
-- Le ton suit la charte : on dit ce qui empêche, et jamais « erreur ».
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('admin.action.delete', 'fr', 'Supprimer', 'Bouton, écrans d''administration'),
  ('admin.action.delete', 'en', 'Delete', 'Button, admin screens'),

-- Même forme que `admin.blocked` : la base donne le motif, l'écran l'encadre.
  ('admin.delete.blocked', 'fr', 'Non supprimable : {reason}',
   'Avertissement à côté d''un bouton Supprimer inerte'),
  ('admin.delete.blocked', 'en', 'Cannot be deleted: {reason}',
   'Warning beside an inert Delete button'),

  ('admin.deleted', 'fr', 'Élément supprimé.', 'Confirmation'),
  ('admin.deleted', 'en', 'Item deleted.', 'Confirmation'),

  ('admin.journal.action.content_deleted', 'fr', 'Contenu supprimé',
   'Journal : une ligne de contenu a été effacée'),
  ('admin.journal.action.content_deleted', 'en', 'Content deleted',
   'Journal: a content row was removed'),

-- Le refus de la base. Il arrive avec son motif, comme OL031 pour la
-- publication : « Suppression impossible : il a déjà été publié. »
  ('error.OL065', 'fr',
   'Cet élément ne peut plus être supprimé : il a servi. Vous pouvez l''archiver.',
   'Refus de la base'),
  ('error.OL065', 'en',
   'This item can no longer be deleted: it has been used. You can archive it.',
   'Database refusal');
