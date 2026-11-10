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

/**
 * Un réglage booléen, lu en base.
 *
 * `app_settings` est lisible par tout client (politique `app_settings_read_all`) :
 * ce sont des réglages de produit, pas des secrets. L'écriture, elle, est
 * réservée à l'administration.
 *
 * Pourquoi le lire côté écran alors que les règles vivent en base : certains
 * réglages ne changent pas une règle, ils changent une PROMESSE affichée. La
 * définition d'un mot touché, par exemple : tant que la source n'existe pas,
 * l'écran ne doit pas l'annoncer. Le repli est donc la valeur la plus prudente.
 */
export async function getAppSettingBool(
  client: SupabaseClient,
  key: string,
  fallback: boolean,
): Promise<boolean> {
  const { data } = await client.from('app_settings').select('value').eq('key', key).maybeSingle();

  return typeof data?.value === 'boolean' ? data.value : fallback;
}

/**
 * Un réglage entier, lu en base. Même raisonnement que `getAppSettingBool` :
 * certains réglages ne changent pas une règle, ils changent un MONTANT ou un
 * nombre affiché. Le repli est la valeur de la migration.
 */
export async function getAppSettingInt(
  client: SupabaseClient,
  key: string,
  fallback: number,
): Promise<number> {
  const { data } = await client.from('app_settings').select('value').eq('key', key).maybeSingle();

  return typeof data?.value === 'number' ? data.value : fallback;
}

/**
 * Un réglage texte, lu en base. Même raisonnement que les deux précédents.
 *
 * La chaîne VIDE est une valeur, pas une absence : le visuel du bandeau
 * d'accueil vide veut dire « montre l'accueil réel de l'élève », et c'est le
 * défaut voulu. Le repli ne s'applique donc qu'à un réglage absent ou d'un
 * autre type.
 */
export async function getAppSettingText(
  client: SupabaseClient,
  key: string,
  fallback: string,
): Promise<string> {
  const { data } = await client.from('app_settings').select('value').eq('key', key).maybeSingle();

  return typeof data?.value === 'string' ? data.value : fallback;
}
