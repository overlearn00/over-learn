import type { AuthError, PostgrestError } from '@over-learn/db';

/**
 * TRADUCTION DES ERREURS.
 *
 * Règle de la phase 1 : jamais un message brut à l'écran. Un message de
 * Postgres ou de GoTrue est écrit pour un développeur — en anglais, parfois
 * avec un nom de contrainte — et un parent n'a pas à le lire. On traduit donc
 * un CODE en clé `ui_strings`, et c'est la base qui porte la phrase.
 *
 * Les codes OL001…OL075 sont les nôtres : ils viennent des fonctions et des
 * triggers de la base, et ont chacun leur clé `error.OLxxx`.
 *
 * Un code faux à la suppression n'en a PAS : `delete_child` et `delete_account`
 * rendent un statut (`wrong_pin`, `locked`) au lieu de lever, sinon
 * l'annulation de la transaction effacerait le comptage des échecs
 * (ADR 0055). L'écran réemploie `pin.gate.wrong` et `error.OL001`.
 */

/** Codes applicatifs levés par la base. Un code inconnu retombe sur error.generic. */
const OWN_CODES = new Set([
  'OL001',
  'OL002',
  'OL003',
  'OL004',
  'OL005',
  'OL006',
  'OL007',
  'OL010',
  'OL011',
  'OL012',
  'OL013',
  'OL014',
  'OL015',
  'OL016',
  'OL017',
  'OL018',
  'OL020',
  'OL030',
  'OL031',
  'OL032',
  'OL033',
  'OL034',
  'OL035',
  'OL036',
  'OL037',
  'OL040',
  'OL050',
  'OL051',
  'OL052',
  'OL053',
  'OL054',
  'OL055',
  'OL056',
  // Formules : la clé du prix Stripe est gelée une fois un prix créé.
  'OL060',
  // Textes d'interface : la syntaxe ICU est vérifiée à l'écriture (phase F).
  // Trois refus distincts, parce que les trois gestes de correction sont
  // différents — recompter des accolades, compléter un pluriel, corriger un
  // nom de trou.
  'OL061',
  'OL062',
  'OL063',
  // Questions fréquentes : déplacement impossible.
  'OL064',
  'OL065',
  'OL066',
  // Suppressions de la famille : le profil demandé n'est pas celui du compte,
  // et le mot de confirmation ne correspond pas (ADR 0055).
  'OL067',
  'OL068',
  // Une série ne s'ouvre pas sur un niveau qui n'est pas celui de l'enfant :
  // le niveau vient de `children.level_code`, et un désaccord est refusé
  // plutôt que remplacé en silence (`start_attempt_session`).
  'OL069',
  // Confort de lecture : la police et le thème sont des listes FERMÉES, donc
  // une valeur hors liste est refusée et non ramenée (ADR 0059). Sans ces deux
  // lignes, le refus retomberait sur « error.generic » et les deux phrases
  // écrites dans `ui_strings` ne seraient jamais lues.
  'OL070',
  'OL071',
  // L'adresse d'un texte est figée hors du brouillon.
  'OL072',
  // Un texte libre dépasse la longueur que la base accepte (ADR 0096).
  'OL073',
  // La clé d'une ligne est figée ; le mot de suppression doit pouvoir se recopier.
  'OL074',
  'OL075',
]);

/** Codes GoTrue (authentification) et leur clé de texte. */
const AUTH_CODES: Record<string, string> = {
  invalid_credentials: 'auth.error.invalidCredentials',
  email_not_confirmed: 'auth.error.emailNotConfirmed',
  user_already_exists: 'auth.error.emailExists',
  email_exists: 'auth.error.emailExists',
  weak_password: 'auth.error.weakPassword',
  validation_failed: 'auth.error.invalidEmail',
  email_address_invalid: 'auth.error.invalidEmail',
  // Inscription publique fermée côté Supabase. Sans cette ligne, le refus
  // retombait sur « L'opération n'a pas abouti. Réessayez. » — un message qui
  // invite à refaire ce qui vient d'échouer, et qui ne peut pas réussir.
  signup_disabled: 'auth.error.signUpClosed',
  email_provider_disabled: 'auth.error.signUpClosed',
  over_email_send_rate_limit: 'auth.error.rateLimit',
  over_request_rate_limit: 'auth.error.rateLimit',
  same_password: 'auth.error.generic',
  reauthentication_needed: 'error.OL004',
  session_not_found: 'auth.error.invalidCredentials',
};

export function dbErrorKey(error: Pick<PostgrestError, 'code' | 'message'> | null): string {
  if (!error) return 'error.generic';
  if (error.code && OWN_CODES.has(error.code)) return `error.${error.code}`;
  // 42501 : refus de privilège ou de politique RLS. Côté parent, cela veut dire
  // « cet élément n'est pas à vous », et c'est ce qu'il faut dire.
  if (error.code === '42501') return 'error.forbidden';
  if (error.code === '23514' || error.code === '22P02') return 'error.generic';
  // 23001 : restrict_violation. Le seul cas du produit est le garde-fou du
  // dernier administrateur, et son message mérite d'être dit en clair plutôt
  // que noyé dans « quelque chose n'a pas fonctionné ».
  if (error.code === '23001') return 'error.lastAdmin';
  return 'error.generic';
}

/**
 * LA PREUVE QU'UNE ÉCRITURE A EU LIEU, ou la clé du refus.
 *
 * Sur un `update` ou un `delete`, la RLS refuse en SILENCE : la ligne est
 * écartée, `error` est nul, et l'écran annonçait « Enregistré » pour zéro ligne
 * touchée. On demande donc l'identifiant de la ligne en retour — l'identifiant,
 * jamais `*`, que les privilèges de colonne d'`exercises` refuseraient :
 *
 *   const refusal = writeErrorKey(
 *     await client.from('themes').update(row).eq('slug', slug).select('slug'),
 *   );
 */
export function writeErrorKey(result: {
  data: readonly unknown[] | null;
  error: Pick<PostgrestError, 'code' | 'message'> | null;
}): string | null {
  if (result.error) return dbErrorKey(result.error);
  return result.data && result.data.length > 0 ? null : 'error.forbidden';
}

export function authErrorKey(error: AuthError | null): string {
  if (!error) return 'error.generic';
  const code = error.code ?? '';
  if (OWN_CODES.has(code)) return `error.${code}`;
  return AUTH_CODES[code] ?? 'auth.error.generic';
}

/**
 * Erreur levée par un appel `rpc` : PostgREST rend le SQLSTATE dans `code`.
 * Les exceptions de nos fonctions arrivent donc ici avec OL001…OL075 intacts.
 */
export function rpcErrorKey(error: { code?: string; message?: string } | null): string {
  if (!error) return 'error.generic';
  return dbErrorKey({ code: error.code ?? '', message: error.message ?? '' });
}
