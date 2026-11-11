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
}

export const EMPTY_FORM_STATE: FormState = { message: null, values: {} };

/** Un refus : le message, et ce que la personne avait tapé. */
export function refused(message: string, values: Record<string, string> = {}): FormState {
  return { message, values };
}
