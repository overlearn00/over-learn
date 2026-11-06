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
