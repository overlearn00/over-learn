-- RETRAIT DES RESSOURCES DE DÉMONSTRATION ILLUSTRÉES — prêt à l'emploi.
--
-- CE FICHIER N'EST PAS UNE MIGRATION, ET C'EST VOULU : posé dans
-- `supabase/migrations/`, il partirait au prochain déploiement, c'est-à-dire
-- avant qu'Aïda ait eu le temps de poser son contenu. Il attend ici.
--
-- QUAND S'EN SERVIR. Quand les vraies ressources illustrées d'Aïda sont
-- publiées, et qu'on veut que les trois démonstrations disparaissent de la
-- Recette (et de la production, le jour venu).
--
-- COMMENT S'EN SERVIR.
--   1. Copier ce fichier dans `supabase/migrations/` sous un nom horodaté
--      NEUF, postérieur à toutes les migrations déjà appliquées :
--        cp docs/retrait/retrait-demo-illustree.sql \
--           supabase/migrations/$(date -u +%Y%m%d%H%M%S)_remove_demo_illustrated_resources.sql
--   2. Ouvrir une pull request. Comme tout le reste : l'ADR 0064 ne fait pas
--      d'exception pour une suppression.
--   3. Après fusion, supprimer `supabase/demo-media/` dans une pull request
--      suivante, puis effacer les trois objets du seau « media » depuis le
--      tableau de bord Supabase. Postgres ne voit pas les fichiers du seau :
--      aucune migration ne peut les emporter. Sans fiche publiée, ils ne sont
--      déjà plus lisibles par personne, mais ils occupent la place.
--
-- L'AUTRE CHEMIN, SANS MIGRATION : depuis l'administration, le bouton
-- « supprimer le contenu de démonstration » appelle `delete_demo_content()`,
-- qui emporte TOUT ce qui porte `is_demo` — y compris le contenu de
-- démonstration des autres lots. Ce fichier-ci ne retire QUE les trois
-- ressources du lot D1, ce qui est le geste plus fin des deux.

delete from public.texts
 where slug in ('demo-prix-au-kilo', 'demo-lire-une-moyenne');

delete from public.lessons
 where slug = 'demo-vingt-cinq-sur-cent';

-- Les fiches d'image en dernier : `media_id` est `on delete set null`, donc une
-- image supprimée avant sa ressource laisserait la ressource derrière elle,
-- sans illustration et sans bruit.
delete from public.media
 where path in (
   'demo/budget-courses.png',
   'demo/pourcentages.png',
   'demo/climat-moyennes.png'
 );
