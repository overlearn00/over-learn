-- Statut `archived` : un contenu retiré de la circulation sans être supprimé.
--
-- Seul dans sa migration : PostgreSQL interdit d'UTILISER une valeur d'enum
-- dans la transaction qui l'ajoute.

alter type public.content_status add value if not exists 'archived';
