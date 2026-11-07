-- Schémas JSON du contenu, version 2 du fichier : ajout de `badge-rule`.
--
-- RECOPIÉ depuis packages/content-schema/generated/content-schemas.sql, qui est
-- lui-même généré depuis les schémas JSON. La fonction est remplacée en entier
-- (create or replace) : elle doit rendre TOUS les schémas, y compris celui de
-- l'exercice, inchangé.
--
-- Changer un schéma existant veut toujours dire : incrémenter sa version,
-- régénérer, écrire une nouvelle migration. Jamais modifier une migration déjà
-- appliquée.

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
    when p_kind = 'badge-rule' and p_version = 1 then $ol_schema${
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://overlearn.fr/schemas/badge-rule.v1.json",
  "title": "Règle d'obtention d'un badge, version 1",
  "description": "La condition qui fait gagner un badge, écrite en DONNÉES et non en code : ajouter un badge doit être un INSERT depuis l'administration, jamais une migration. Le type est fermé : une règle inconnue serait acceptée en base mais jamais évaluée, donc un badge impossible à gagner sans que personne ne comprenne pourquoi.",
  "type": "object",
  "required": [
    "type"
  ],
  "oneOf": [
    {
      "title": "Un nombre de bonnes réponses",
      "required": [
        "type",
        "count"
      ],
      "additionalProperties": false,
      "properties": {
        "type": {
          "const": "correct_answers"
        },
        "count": {
          "type": "integer",
          "minimum": 1,
          "maximum": 10000
        },
        "without_hints": {
          "type": "boolean",
          "description": "Si vrai, seules les bonnes réponses obtenues sans indice comptent."
        },
        "subject_code": {
          "type": "string",
          "pattern": "^[a-z-]{2,32}$",
          "description": "Limite le compte à une matière. Absent = toutes matières."
        }
      }
    },
    {
      "title": "Des jours d'affilée avec au moins une réponse",
      "required": [
        "type",
        "count"
      ],
      "additionalProperties": false,
      "properties": {
        "type": {
          "const": "streak_days"
        },
        "count": {
          "type": "integer",
          "minimum": 2,
          "maximum": 365
        }
      }
    },
    {
      "title": "Un taux de réussite dans une matière",
      "required": [
        "type",
        "subject_code",
        "threshold_pct",
        "min_answers"
      ],
      "additionalProperties": false,
      "properties": {
        "type": {
          "const": "subject_mastery"
        },
        "subject_code": {
          "type": "string",
          "pattern": "^[a-z-]{2,32}$"
        },
        "threshold_pct": {
          "type": "integer",
          "minimum": 50,
          "maximum": 100
        },
        "min_answers": {
          "type": "integer",
          "minimum": 5,
          "maximum": 1000,
          "description": "Plancher de réponses avant de parler de maîtrise : 100 % sur deux questions ne veut rien dire."
        }
      }
    }
  ]
}$ol_schema$::jsonb
    else null
  end
$ol_fn$;

comment on function public.content_schema is
  'Schema JSON d''un type de contenu, pour validation par pg_jsonschema. Genere depuis packages/content-schema.';
