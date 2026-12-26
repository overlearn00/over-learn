import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale, type Translator } from '@over-learn/i18n';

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
 * LES NIVEAUX TELS QUE L'ÉQUIPE DOIT LES VOIR : les fermés compris, marqués.
 *
 * Onze écrans d'administration filtrent par niveau avec la liste des niveaux
 * ACTIFS. Si fermer la Cinquième la retirait de ces filtres, le contenu
 * qu'Aïda y écrit deviendrait introuvable dans l'outil même qui sert à
 * l'écrire — alors que le but de la fermeture est précisément de PRÉPARER
 * l'ouverture. On prépare un niveau fermé ; on ne peut donc pas le cacher à
 * qui le prépare.
 *
 * Ce n'est pas une entorse à la règle du dessus : la politique
 * `school_levels_write_staff` est `for all`, donc `admin` et `editor` ont déjà
 * le droit de LIRE les niveaux fermés — et eux seuls. Cette fonction ne
 * contourne rien ; elle n'ajoute pas le filtre `is_active` que la RLS
 * n'impose pas à l'équipe. Un compte `support` ou `tutor`, lui, ne verra que
 * les niveaux actifs : c'est la RLS qui le décide, pas cette ligne.
 *
 * Le marquage passe par `ui_strings` (`admin.level.closedOption`) : un niveau
 * fermé qui s'afficherait comme les autres ferait écrire du contenu pour un
 * niveau qu'aucune famille ne voit, sans que rien ne le dise.
 */
export async function getStaffLevels(
  client: SupabaseClient,
  locale: Locale,
  t: Translator,
): Promise<{ value: string; label: string }[]> {
  const { data } = await client
    .from('school_levels')
    .select('code, label, is_active')
    .order('sort_order');

  return (data ?? []).map((row) => {
    const label = row.label as Record<string, string> | null;
    const text = label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code;
    return {
      value: row.code,
      label: row.is_active ? text : t('admin.level.closedOption', { label: text }),
    };
  });
}

export interface StaffSubject {
  value: string;
  label: string;
  isActive: boolean;
}

/**
 * Toutes les matières, fermées comprises. La politique `subjects_write_staff`
 * donne déjà ce droit de lecture à l'équipe éditoriale, et à elle seule.
 */
export async function getStaffSubjects(
  client: SupabaseClient,
  locale: Locale,
): Promise<StaffSubject[]> {
  const { data } = await client
    .from('subjects')
    .select('code, label, is_active')
    .order('sort_order');

  return (data ?? []).map((row) => {
    const label = row.label as Record<string, string> | null;
    return {
      value: row.code,
      label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code,
      isActive: row.is_active,
    };
  });
}

/**
 * Les matières qu'un formulaire propose : les ouvertes, plus celle qui est
 * ENREGISTRÉE, même fermée depuis. Sans elle, la liste affichait la première
 * matière et l'enregistrait — un exercice changeait de matière pour une virgule.
 */
export function subjectChoices(
  subjects: StaffSubject[],
  stored: string,
): { value: string; label: string }[] {
  return subjects
    .filter((subject) => subject.isActive || subject.value === stored)
    .map(({ value, label }) => ({ value, label }));
}

/**
 * LES NIVEAUX PROPOSÉS DANS LA FICHE D'UN ENFANT DÉJÀ INSCRIT.
 *
 * Le défaut que cette fonction existe pour empêcher, et il est grave : fermer
 * la Seconde pendant qu'un enfant y est inscrit retirait SON niveau du menu de
 * sa fiche. Le champ désignait alors un autre niveau que celui que la base
 * contient, et un simple « Enregistrer » — par exemple après avoir corrigé le
 * prénom — changeait le niveau de l'enfant sans que personne ne l'ait demandé.
 *
 * Le niveau de l'enfant reste donc dans la liste, à sa place dans l'ordre
 * scolaire, et sélectionné. La lecture d'un niveau fermé par son parent est un
 * droit posé en base (`school_levels_read_own_child`), pas une exception
 * écrite ici : iOS et Android lisent la même chose par le même chemin.
 *
 * `closed` dit à l'écran d'expliquer la situation au parent. Sans phrase, un
 * niveau qui n'existe plus ailleurs dans le produit n'aurait aucune raison
 * d'apparaître ici.
 */
export async function getLevelsForChild(
  client: SupabaseClient,
  locale: Locale,
  childLevelCode: string,
): Promise<{ options: { value: string; label: string }[]; closed: boolean }> {
  const { data } = await client
    .from('school_levels')
    .select('code, label, is_active')
    .order('sort_order');

  const rows = data ?? [];
  // Un parent peut voir un niveau fermé qui est celui d'un AUTRE de ses
  // enfants : il n'a pas à devenir un choix pour celui-ci. Seul le niveau de
  // cet enfant survit à sa fermeture, dans sa propre fiche.
  const kept = rows.filter((row) => row.is_active || row.code === childLevelCode);

  return {
    options: kept.map((row) => {
      const label = row.label as Record<string, string> | null;
      return {
        value: row.code,
        label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code,
      };
    }),
    closed: kept.some((row) => row.code === childLevelCode && !row.is_active),
  };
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
