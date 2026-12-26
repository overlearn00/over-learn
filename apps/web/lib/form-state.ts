/**
 * L'ÉTAT RENVOYÉ PAR UN FORMULAIRE REFUSÉ.
 *
 * POURQUOI CE FICHIER EXISTE. Jusqu'à la recette du 11 novembre 2026, un
 * formulaire refusé repartait par une redirection : l'erreur voyageait dans
 * l'adresse (`?e=clé`) et la page se reconstruisait depuis la base. Les valeurs
 * tapées, elles, n'existaient plus nulle part. Un exercice de quinze lignes
 * refusé pour une proposition manquante, et tout était à retaper — c'est le
 * défaut n° 4 du rapport, et le n° 16 pour l'adresse de connexion.
 *
 * POURQUOI PAS UN TÉMOIN D'ÉCHO. C'était plus court. `lib/cookie-names.ts` pose
 * que les témoins de ce produit ne portent AUCUNE donnée personnelle : une
 * adresse électronique ou un brouillon d'exercice en seraient. Et un témoin
 * survit à la page, donc au navigateur partagé.
 *
 * POURQUOI PAS L'ADRESSE. Une adresse électronique dans une URL se retrouve
 * dans l'historique, dans les journaux du serveur et dans le champ `Referer`
 * envoyé au site suivant.
 *
 * `useActionState` ne stocke rien : les valeurs reviennent dans la RÉPONSE de
 * l'action, le temps d'un rendu. Et le formulaire reste utilisable sans
 * JavaScript — React rejoue l'action au prochain envoi, c'est seulement le
 * retour des valeurs qui demande le script.
 *
 * CE QUI NE REVIENT JAMAIS : un mot de passe, un code parental, un code à usage
 * unique. Le champ est laissé vide, et c'est voulu.
 */

export interface FormState {
  /**
   * Le message à afficher, DÉJÀ traduit.
   *
   * L'action le résout avec `ui_strings` côté serveur plutôt que de rendre une
   * clé : un composant client n'a pas de traducteur, et lui envoyer tout le
   * dictionnaire des erreurs possibles pour qu'il en choisisse une serait un
   * poids mort dans chaque page.
   */
  message: string | null;
  /** Les valeurs à remettre dans les champs. Jamais un secret. */
  values: Record<string, string>;
  /**
   * Le nombre de refus déjà essuyés par ce formulaire.
   *
   * Il sert de `key` aux champs. Sans clé qui change, React garde le noeud
   * déjà monté et `defaultValue` ne vaut que pour le PREMIER rendu : les
   * valeurs renvoyées n'apparaîtraient jamais. Deux refus de suite avec la
   * même saisie doivent donc donner deux clés différentes — d'où un compteur
   * plutôt qu'une empreinte des valeurs.
   */
  revision: number;
  /** Le reproche fait à un champ précis, par nom de champ. Déjà traduit. */
  errors: Record<string, string>;
}

export const EMPTY_FORM_STATE: FormState = { message: null, values: {}, revision: 0, errors: {} };

/** Un refus : le message, et ce que la personne avait tapé. */
export function refused(
  previous: FormState,
  message: string,
  values: Record<string, string> = {},
  errors: Record<string, string> = {},
): FormState {
  return { message, values, revision: previous.revision + 1, errors };
}

/**
 * Tout ce qui a été tapé, pour le rendre après un refus.
 *
 * Une case décochée n'est PAS envoyée par le navigateur : sans la nommer, elle
 * reviendrait cochée. Les champs que React ajoute (`$ACTION_…`) ne sont pas de
 * la saisie. À n'employer que sur un formulaire sans secret.
 */
export function typedFields(
  formData: FormData,
  checkboxes: readonly string[] = [],
): Record<string, string> {
  const values: Record<string, string> = Object.fromEntries(checkboxes.map((name) => [name, '']));
  for (const [name, value] of formData.entries()) {
    if (typeof value === 'string' && !name.startsWith('$')) values[name] = value;
  }
  return values;
}

/**
 * UN MESSAGE VENU DE L'ADRESSE, et non de la réponse d'une action.
 *
 * Pourquoi cette pièce existe. Les écrans qui portent un formulaire client ont
 * DEUX sources de message : la redirection d'un geste précédent (`?ok=`,
 * `?e=`) et la réponse de l'action en cours. Chacune avait sa propre zone
 * `aria-live`, donc deux sur la même page — ce que `FormStatus` interdit en
 * toutes lettres depuis la phase 1 : « un lecteur d'écran les annoncerait en
 * concurrence ».
 *
 * Un test de bout en bout l'a attrapé avant que quiconque ne l'entende : sur
 * `/connexion`, le message « Compte supprimé » et la zone vide du formulaire
 * cohabitaient. Le formulaire porte donc la SEULE zone, et reçoit ce qui vient
 * de l'adresse.
 */
export interface Notice {
  message: string;
  kind: 'error' | 'success';
}

/** Le message de l'adresse, résolu côté serveur. `undefined` s'il n'y en a pas. */
export function noticeFrom(
  t: (key: string) => string,
  errorKey?: string | undefined,
  successKey?: string | undefined,
): Notice | undefined {
  if (errorKey) return { message: t(errorKey), kind: 'error' };
  if (successKey) return { message: t(successKey), kind: 'success' };
  return undefined;
}
