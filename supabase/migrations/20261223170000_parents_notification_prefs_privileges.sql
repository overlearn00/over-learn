-- Le parent lit et règle SA préférence de messages.
--
-- Défaut corrigé : `notification_prefs` a été ajoutée après le passage de
-- `public.parents` aux privilèges de colonne, sans être ajoutée aux grants.
-- La lecture et l'écriture étaient donc refusées à `authenticated` : la case
-- « recevoir les messages » n'enregistrait rien, et le site annonçait pourtant
-- que c'était fait.
--
-- La RLS ne change pas : un parent n'atteint que sa propre ligne. `pin_hash`,
-- `is_test_account` et `timezone` restent hors des grants.

grant select (notification_prefs), update (notification_prefs)
  on public.parents to authenticated;

-- SANS CECI, AUCUNE ÉCRITURE DIRECTE D'UN PARENT NE PASSAIT.
--
-- La contrainte `parents_timezone_known` appelle cette fonction à chaque
-- écriture d'une ligne, avec les droits de celui qui écrit, même quand le fuseau
-- ne change pas. Personne ne l'avait accordée à `authenticated` : le nom affiché
-- et la langue des réglages étaient donc refusés eux aussi (42501). Elle compare
-- un nom à la liste publique des fuseaux de Postgres, et ne lit aucune donnée.
grant execute on function public.is_known_timezone(text) to authenticated;
