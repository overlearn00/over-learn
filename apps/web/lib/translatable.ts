import { DEFAULT_LOCALE } from '@over-learn/i18n';

/**
 * Pose dans un champ traduisible les langues qui viennent d'être tapées, et
 * garde toutes les autres.
 *
 * Une langue vidée est RETIRÉE, pas écrite vide : la cascade de repli doit voir
 * un trou, pas un blanc. Sans français il ne reste rien à montrer, et la base
 * refuse un champ traduit sans lui : le champ entier vaut alors `null`.
 */
export function mergeLanguages(
  stored: unknown,
  typed: Record<string, string>,
): Record<string, string> | null {
  const merged = { ...((stored as Record<string, string> | null) ?? {}) };
  for (const [lang, value] of Object.entries(typed)) {
    if (value.length === 0) delete merged[lang];
    else merged[lang] = value;
  }
  return merged[DEFAULT_LOCALE] ? merged : null;
}
