/**
 * CE QU'UN GESTE D'ADMINISTRATION RÉPOND, à la page comme à l'application.
 *
 * Une clé de texte dans les deux cas, jamais un message brut : la page la met
 * dans son adresse de retour, l'application la cherche dans `ui_strings`.
 */
export type Outcome = { ok: string } | { error: string; status: RefusalStatus };

/**
 * 400 : ce qui est envoyé ne convient pas. 401 : pas de session valable.
 * 403 : pas administrateur, ou pas de second facteur. 409 : la base refuse dans
 * l'état actuel. 502 : un service extérieur n'a pas répondu comme prévu.
 */
export type RefusalStatus = 400 | 401 | 403 | 409 | 502;

const STATUS: Record<string, RefusalStatus> = {
  'error.forbidden': 403,
  'error.OL032': 403,
  'error.OL033': 403,
  'error.OL052': 400,
  'error.OL055': 400,
  'admin.simulation.noChild': 400,
  'auth.error.invalidEmail': 400,
  'error.generic': 502,
  'auth.error.generic': 502,
  'auth.error.rateLimit': 502,
};

/** Un refus, avec le statut qui correspond à sa clé. */
export function refusal(key: string, status: RefusalStatus = STATUS[key] ?? 409): Outcome {
  return { error: key, status };
}

/** L'adresse de retour d'une page de l'administration, message compris. */
export function outcomePath(page: string, outcome: Outcome): string {
  return 'ok' in outcome ? `${page}?ok=${outcome.ok}` : `${page}?e=${outcome.error}`;
}
