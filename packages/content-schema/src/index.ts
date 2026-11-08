/**
 * Forme du contenu d'un exercice, partagée par les trois clients.
 *
 * Le schéma JSON de `schemas/` est la source de vérité : Postgres le fait
 * respecter à l'écriture (pg_jsonschema), et ces types décrivent la même forme
 * côté TypeScript. Les deux sont régénérés ensemble, la CI vérifie la dérive.
 */
import exerciseV1 from '../schemas/exercise.v1.json';

export const exerciseSchemaV1 = exerciseV1;

/** Version de schéma écrite dans la colonne `schema_version`. */
export const EXERCISE_SCHEMA_VERSION = 1;

export interface ExerciseChoice {
  id: string;
  label: string;
}

export interface ExerciseContentPayload {
  prompt: string;
  choices: ExerciseChoice[];
  explanation: string;
}

/** Clés = codes de langue. `fr` est toujours présent. */
export type ExerciseContent = { fr: ExerciseContentPayload } & Record<
  string,
  ExerciseContentPayload
>;

/** Identifiants de choix, lus sur la version française qui fait foi. */
export function choiceIds(content: ExerciseContent): string[] {
  return content.fr.choices.map((choice) => choice.id);
}

import badgeRuleV1 from '../schemas/badge-rule.v1.json';

export const badgeRuleSchemaV1 = badgeRuleV1;

/** Version de schéma écrite dans `badges.rule_schema_version`. */
export const BADGE_RULE_SCHEMA_VERSION = 1;

/**
 * Règles d'obtention d'un badge. Le type est fermé des deux côtés : le schéma
 * JSON refuse une règle inconnue à l'écriture, et la fonction SQL ne saurait
 * pas l'évaluer. Ajouter un type demande donc les deux, ce qui est voulu — un
 * badge impossible à gagner est pire qu'un badge absent.
 */
export type BadgeRule =
  | { type: 'correct_answers'; count: number; without_hints?: boolean; subject_code?: string }
  | { type: 'streak_days'; count: number }
  | {
      type: 'subject_mastery';
      subject_code: string;
      threshold_pct: number;
      min_answers: number;
    };

import lessonV1 from '../schemas/lesson.v1.json';

export const lessonSchemaV1 = lessonV1;

/** Version de schéma écrite dans `lessons.schema_version`. */
export const LESSON_SCHEMA_VERSION = 1;

/** Nature d'une section de leçon. La liste est fermée des deux côtés : le
 *  schéma JSON la refuse à l'écriture si elle est inconnue, et l'écran ne
 *  saurait pas quel mot afficher. */
export const LESSON_SECTION_KINDS = ['notion', 'exemple', 'astuce'] as const;

export type LessonSectionKind = (typeof LESSON_SECTION_KINDS)[number];

export interface LessonSection {
  heading: string;
  body: string;
  kind?: LessonSectionKind;
}

export interface LessonContentPayload {
  summary: string;
  sections: LessonSection[];
}

/** Clés = codes de langue. `fr` est toujours présent. */
export type LessonContent = { fr: LessonContentPayload } & Record<string, LessonContentPayload>;
