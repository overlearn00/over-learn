-- ============================================================================
-- LES TEXTES DE L'ALLER-RETOUR EXPORT / IMPORT (recette du 11 novembre 2026,
-- n° 6 à 8).
--
-- L'import ne savait que créer : réimporter un fichier exporté se heurtait aux
-- identifiants déjà pris, et les exercices, qui n'avaient aucune clé, se
-- dédoublaient en silence. Le choix « mettre à jour l'existant » est la pièce
-- manquante, et il demande d'être expliqué : coché par mégarde, il remplace du
-- contenu.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('admin.import.update', 'fr', 'Mettre à jour les éléments déjà présents',
   'Case à cocher du panneau d''import'),
  ('admin.import.update', 'en', 'Update items that already exist',
   'Import panel checkbox'),

-- On dit ce qui se passe, et ce qui ne se passe PAS : le statut ne bouge pas.
-- C'est la question qu'Aïda se posera avant de cocher.
  ('admin.import.update.hint', 'fr',
   'Sans cette case, une ligne dont l''identifiant existe déjà est refusée. Avec elle, l''élément existant est remplacé par la ligne du fichier. Son statut ne change jamais : un élément publié reste publié, un brouillon reste un brouillon.',
   'Aide de la case « mettre à jour »'),
  ('admin.import.update.hint', 'en',
   'Without this box, a row whose identifier already exists is refused. With it, the existing item is replaced by the row from the file. Its status never changes: a published item stays published, a draft stays a draft.',
   'Hint for the update checkbox'),

  ('admin.import.updated', 'fr', 'Dont {updated} mis à jour.',
   'Détail du bilan d''import, quand des éléments ont été remplacés'),
  ('admin.import.updated', 'en', 'Of which {updated} updated.',
   'Import summary detail, when items were replaced');

-- `admin.journal.action.content_imported` existe déjà depuis la phase 3d :
-- l'import était tracé avant que le journal ne sache nommer le reste.

-- Le bilan parlait de « créés » : il peut maintenant porter des mises à jour.
-- Les mêmes trous, donc la garde ICU l'accepte — y ajouter un nom serait
-- refusé (OL063), et c'est pour cela que le détail a sa propre clé.
--
-- Mis à jour SEULEMENT si la valeur est encore celle de la migration d'origine.
update public.ui_strings
   set value = '{imported, plural, one {# élément traité} other {# éléments traités}}, {rejected, plural, one {# ligne refusée} other {# lignes refusées}}.'
 where key = 'admin.import.done'
   and lang = 'fr'
   and value = '{imported, plural, one {# élément créé} other {# éléments créés}} en brouillon, {rejected, plural, one {# ligne refusée} other {# lignes refusées}}.';

update public.ui_strings
   set value = '{imported, plural, one {# item} other {# items}} processed, {rejected, plural, one {# row} other {# rows}} refused.'
 where key = 'admin.import.done'
   and lang = 'en'
   and value = '{imported, plural, one {# item} other {# items}} created as drafts, {rejected, plural, one {# row} other {# rows}} refused.';

-- La colonne « correct » n'est plus vide à l'export (n° 7). La phrase qui
-- l'annonçait disait exactement le contraire de ce qui se passe maintenant, et
-- un avertissement faux est pire qu'aucun.
--
-- Mis à jour SEULEMENT si la valeur est encore celle de la migration d'origine.
update public.ui_strings
   set value = 'La colonne « correct » est remplie à l''export, pour l''équipe éditoriale seulement : le fichier se réimporte donc tel quel, sans retaper les bonnes réponses.'
 where key = 'admin.export.answerColumn'
   and lang = 'fr'
   and value = 'La colonne « correct » est vide à l''export : la bonne réponse n''est pas lisible dans la table, même par l''équipe, depuis l''audit de la phase 2.';

update public.ui_strings
   set value = 'The « correct » column is filled on export, for the editorial team only: the file can be re-imported as is, without retyping the answers.'
 where key = 'admin.export.answerColumn'
   and lang = 'en'
   and value = 'The « correct » column is empty on export: the answer is not readable in the table, even for staff.';
