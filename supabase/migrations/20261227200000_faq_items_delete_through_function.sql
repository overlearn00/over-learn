-- UNE QUESTION FRÉQUENTE NE SE SUPPRIME QUE PAR `delete_content`.
--
-- La fiche d'une question la supprimait directement dans la table, quand la
-- liste passait par `delete_content`. Le même bouton n'avait donc pas la même
-- règle : depuis la fiche, une question déjà publiée partait sans être
-- retenue par `content_delete_check`.
--
-- Le site appelle maintenant la fonction dans les deux cas, comme Android et
-- iOS. Le droit direct n'a plus d'usage, et le laisser rendrait la règle
-- contournable par un simple appel à l'API.
--
-- `delete_content` n'en dépend pas : elle est SECURITY DEFINER, donc elle
-- supprime avec les droits de son propriétaire, après avoir vérifié le rôle de
-- l'appelant.
--
-- La politique `faq_items_write_staff` reste telle quelle : elle couvre aussi
-- la lecture, la création et la modification, et sans le droit de table elle
-- n'autorise aucune suppression.

revoke delete on public.faq_items from authenticated;
