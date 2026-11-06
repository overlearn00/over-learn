-- Document de référence : le Pitch, pas l'ancien document MVP.
--
-- Le Pitch dit CP -> Terminale ; l'ancien document MVP disait « 4e et 3e
-- d'abord, puis 6e et 5e ». Les commentaires du schéma renvoyaient au second.
-- On corrige ici plutôt qu'en modifiant une migration déjà appliquée.

comment on table public.school_levels is
  'Référentiel des niveaux, CP -> Terminale (document de référence : le Pitch). is_active ouvre un niveau sans migration.';

comment on column public.school_levels.is_active is
  'Niveau proposé aux familles. Permet d''ouvrir ou de fermer un niveau par une simple écriture, sans déploiement.';
