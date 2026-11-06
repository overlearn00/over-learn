import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';

/**
 * Référentiels lus en base, jamais écrits dans le code : ouvrir ou fermer un
 * niveau scolaire doit rester une écriture dans `school_levels.is_active`,
 * sans migration ni déploiement. La politique RLS ne montre que les niveaux
 * actifs, donc une liste fermée côté client est impossible à oublier.
 */
export async function getActiveLevels(
  client: SupabaseClient,
  locale: Locale,
): Promise<{ value: string; label: string }[]> {
  const { data } = await client
    .from('school_levels')
    .select('code, label')
    .eq('is_active', true)
    .order('sort_order');

  return (data ?? []).map((row) => {
    const label = row.label as Record<string, string> | null;
    return {
      value: row.code,
      label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code,
    };
  });
}
