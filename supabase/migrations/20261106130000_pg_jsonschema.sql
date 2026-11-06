-- Validation du contenu par schéma JSON, côté base.
--
-- Pourquoi en base et pas seulement côté admin : trois clients écriront un jour
-- du contenu (web aujourd'hui, imports en masse demain). Une validation qui vit
-- dans l'application ne protège que l'application.

create extension if not exists pg_jsonschema with schema extensions;

-- Les contraintes CHECK sont évaluées avec les droits de celui qui écrit :
-- sans EXECUTE, un éditeur ne pourrait plus enregistrer un exercice.
grant execute on function extensions.jsonb_matches_schema(json, jsonb) to authenticated;
