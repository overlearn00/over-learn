-- Schémas JSON du contenu, version 1.
--
-- RECOPIÉ depuis packages/content-schema/generated/content-schemas.sql, qui est
-- lui-même généré depuis les schémas JSON. Changer un schéma veut dire :
-- incrémenter sa version, régénérer, et écrire une NOUVELLE migration — jamais
-- modifier celle-ci, déjà appliquée.

-- GÉNÉRÉ par : pnpm content-schema:build
-- Source : packages/content-schema/schemas/. Ne pas éditer à la main.
create or replace function public.content_schema(p_kind text, p_version integer)
returns jsonb
language sql
immutable
set search_path = ''
as $ol_fn$
  select case
    when p_kind = 'exercise' and p_version = 1 then $ol_schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://overlearn.fr/schemas/exercise.v1.json",
  "title": "Contenu d'un exercice, version 1",
  "description": "Objet dont les clés sont des codes de langue. Le français est obligatoire : c'est la langue de repli, son absence rendrait l'exercice inaffichable.",
  "type": "object",
  "required": [
    "fr"
  ],
  "minProperties": 1,
  "propertyNames": {
    "pattern": "^[a-z]{2}$"
  },
  "additionalProperties": {
    "type": "object",
    "required": [
      "prompt",
      "choices",
      "explanation"
    ],
    "additionalProperties": false,
    "properties": {
      "prompt": {
        "type": "string",
        "minLength": 1,
        "maxLength": 2000
      },
      "explanation": {
        "type": "string",
        "minLength": 1,
        "maxLength": 2000,
        "description": "Obligatoire : le produit vérifie la compréhension, une bonne réponse sans explication n'apprend rien."
      },
      "choices": {
        "type": "array",
        "minItems": 2,
        "maxItems": 6,
        "items": {
          "type": "object",
          "required": [
            "id",
            "label"
          ],
          "additionalProperties": false,
          "properties": {
            "id": {
              "type": "string",
              "pattern": "^[a-z0-9_-]{1,16}$"
            },
            "label": {
              "type": "string",
              "minLength": 1,
              "maxLength": 500
            }
          }
        }
      }
    }
  }
}$ol_schema$::jsonb
    else null
  end
$ol_fn$;

comment on function public.content_schema is
  'Schema JSON d''un type de contenu, pour validation par pg_jsonschema. Genere depuis packages/content-schema.';

revoke execute on function public.content_schema(text, integer) from public, anon, authenticated;
grant execute on function public.content_schema(text, integer) to authenticated;
