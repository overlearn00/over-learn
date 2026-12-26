/**
 * Chargement des textes depuis Postgres. Une seule lecture : on prend le
 * français ET la langue demandée, parce qu'un repli qui exige un second
 * aller-retour réseau ne sert à rien hors-ligne.
 *
 * UNE BASE INJOIGNABLE N'EST PAS UNE ERREUR DE PROGRAMMATION : c'est un état
 * que le site doit traverser debout. Jusqu'au 2026-11-06 cette fonction levait
 * sur `error`, et le premier déploiement Vercel l'a prouvé : la base distante
 * était encore vide, « Could not find the table 'public.ui_strings' » est
 * remontée jusqu'au rendu, et le site entier a répondu 500 — pas une page sans
 * textes, pas une page en anglais : rien. Le fichier de repli français était
 * pourtant déjà dans le bundle.
 *
 * ---
 *
 * OÙ ATTRAPER, ET POURQUOI ICI (choix par élimination)
 *
 * - Pas chez l'appelant (une page, un `layout`, une action) : il y en a six
 *   aujourd'hui et un de plus à chaque écran. Une protection qu'il faut penser
 *   à écrire est une protection déjà oubliée, et l'oubli ne se voit qu'en
 *   production, sur la page qu'on n'a pas protégée.
 * - Pas dans `createServerTranslator` : il reçoit deux dictionnaires déjà
 *   constitués. À ce niveau, « la base est tombée » et « la base est vide » ont
 *   exactement la même forme — deux objets sans clés — et la trace du journal
 *   ne pourrait plus dire laquelle des deux s'est produite, ni porter le code
 *   d'erreur de Postgres.
 * - Ici, dans `loadUiStrings` : c'est le seul endroit qui voit la panne, et le
 *   seul par lequel passent les trois clients. Le web y gagne tout de suite ;
 *   iOS et Android lisent le même `fallback.fr.json` par leur propre chemin.
 *
 * Et l'échec reste LISIBLE dans la valeur de retour (`degraded`) : la fonction
 * ne rend pas un silence qu'on prendrait pour une base vide.
 *
 * ---
 *
 * TOUT OU RIEN SUR L'ERREUR, CLÉ PAR CLÉ SUR LE RESTE
 *
 * `data` peut revenir avec des lignes ET une erreur (requête interrompue,
 * délai dépassé en cours de lecture). Dans ce cas les lignes lues sont
 * jetées, toutes : on sert le fichier embarqué seul. Mélanger une base à
 * moitié lue et le fichier embarqué donnerait une page où certains textes
 * datent de la dernière génération et d'autres de maintenant, sans que rien,
 * à l'écran ni dans le journal, ne dise lesquels. Un écran incohérent qu'on ne
 * peut pas diagnostiquer coûte plus cher qu'un écran uniformément vieux de
 * quelques heures.
 *
 * En revanche, quand la lecture réussit, la fusion clé par clé est VOULUE et
 * reste en place : une clé qu'Aïda vient d'ajouter en base n'est pas encore
 * dans le fichier embarqué, et une clé supprimée en base y est encore. C'est
 * la cascade du projet, et elle travaille au grain de la clé — pas du
 * dictionnaire entier.
 *
 * Une ligne lue dont la valeur est vide ou blanche est traitée comme non lue :
 * sinon un `value = ''` en base masquerait le texte embarqué et rendrait un
 * trou à l'écran, ce que personne n'a demandé en vidant un champ.
 *
 * ---
 *
 * COMMENT LA PANNE SE VOIT
 *
 * Une ligne sur la sortie d'erreur du serveur, par lecture échouée, préfixée
 * `[i18n]` comme le reste du dépôt (`[paiement]`). Vercel l'archive dans les
 * journaux d'exécution ; en local elle sort dans le terminal. Pas d'analytics,
 * pas de service tiers : le projet n'en a aucun et n'en aura pas. Volontairement
 * une ligne par lecture et non une seule au premier échec — c'est le volume qui
 * attire l'œil, et un repli silencieux pendant trois jours est précisément le
 * piège qu'on veut rendre impossible.
 */
import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from './locale';
import { createTranslator, mergeStrings, type Translator, type UiStrings } from './strings';

export interface LoadedUiStrings {
  requested: UiStrings;
  french: UiStrings;
  /**
   * `true` quand la lecture a échoué : `requested` et `french` sont vides et
   * c'est le fichier embarqué qui porte la page. Exposé pour que l'appelant
   * puisse le dire (bandeau d'administration, test de fumée) sans relire le
   * journal, et pour qu'un appel direct ne confonde pas une panne avec une
   * base vide.
   */
  degraded: boolean;
}

const NOTHING_READ: UiStrings = Object.freeze({});

/** Une ligne de `ui_strings` réduite à ce que la cascade utilise. */
export interface UiStringValue {
  key: string;
  lang: string;
  value: string;
}

/** Le plafond d'une réponse de PostgREST (`max_rows`). */
const PAGE_SIZE = 1000;

/**
 * TOUTES les lignes de ces langues, par tranches.
 *
 * PostgREST coupe une réponse à mille lignes SANS erreur. Passé ce nombre, le
 * site servait la moitié de l'anglais en français, et une correction publiée en
 * base pouvait ne jamais paraître (vu en ligne le 2026-12-26 ; les deux
 * applications lisaient déjà par tranches). La première réponse annonce le
 * total, les suivantes partent ensemble : deux allers-retours, jamais plus.
 *
 * Lève si une tranche échoue ou si le compte n'y est pas : un corpus incomplet
 * ne se voit pas à l'écran, il doit donc se dire.
 */
export async function readAllUiStrings(
  client: SupabaseClient,
  langs: readonly string[],
): Promise<UiStringValue[]> {
  const read = async (from: number) => {
    const { data, error, count } = await client
      .from('ui_strings')
      .select('key, lang, value', { count: 'exact' })
      .in('lang', [...langs])
      .order('lang')
      .order('key')
      .range(from, from + PAGE_SIZE - 1);
    // `error` rempli : on jette `data` même s'il porte des lignes (voir en-tête).
    if (error) throw error;
    return { rows: data ?? [], total: count ?? 0 };
  };

  const first = await read(0);
  const offsets: number[] = [];
  for (let from = PAGE_SIZE; from < first.total; from += PAGE_SIZE) offsets.push(from);
  const others = await Promise.all(offsets.map(read));

  const rows = [first, ...others].flatMap((page) => page.rows);
  if (rows.length < first.total) {
    throw new Error(`${rows.length} lignes lues sur ${first.total}`);
  }
  return rows;
}

function traceFailure(locale: Locale, reason: string, code?: string): LoadedUiStrings {
  const where = code ? `${code} ${reason}` : reason;
  console.error(
    `[i18n] lecture de ui_strings impossible (langue demandée : ${locale}) : ${where}` +
      ` — repli français embarqué servi, les textes publiés depuis la dernière` +
      ` génération de fallback.fr.json ne paraissent pas`,
  );
  return { requested: NOTHING_READ, french: NOTHING_READ, degraded: true };
}

export async function loadUiStrings(
  client: SupabaseClient,
  locale: Locale,
): Promise<LoadedUiStrings> {
  const langs = locale === DEFAULT_LOCALE ? [DEFAULT_LOCALE] : [locale, DEFAULT_LOCALE];

  let rows: readonly UiStringValue[];
  try {
    rows = await readAllUiStrings(client, langs);
  } catch (cause) {
    // supabase-js emballe d'ordinaire la panne réseau dans `error`, mais pas
    // toujours : une URL absente, un client mal construit ou une requête
    // abandonnée lèvent avant d'avoir un objet de réponse. Ces chemins
    // produisaient aussi un 500, et pour la même mauvaise raison.
    const { message, code } = (cause ?? {}) as { message?: string; code?: string };
    return traceFailure(locale, message ?? String(cause), code);
  }

  const french: Record<string, string> = {};
  const requested: Record<string, string> = {};
  for (const row of rows) {
    if (row.value.trim() === '') continue;
    if (row.lang === DEFAULT_LOCALE) french[row.key] = row.value;
    if (row.lang === locale) requested[row.key] = row.value;
  }
  return { requested, french, degraded: false };
}

/**
 * Reste volontairement mince : il ne connaît pas la panne, il assemble. Quand
 * la base est tombée, les deux dictionnaires sont vides et la cascade de
 * `createTranslator` descend d'elle-même jusqu'au fichier embarqué — c'est le
 * même chemin que pour une clé isolée qui manque, et il n'y en a qu'un à
 * relire.
 */
export async function createServerTranslator(
  client: SupabaseClient,
  locale: Locale,
): Promise<Translator> {
  const { requested, french } = await loadUiStrings(client, locale);
  return createTranslator({
    strings: mergeStrings(french, requested),
    frenchStrings: french,
    locale,
  });
}
