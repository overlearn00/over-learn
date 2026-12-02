'use server';

import { getLocale } from '@/lib/i18n';
import { getActiveChildId, requireOnboardedParent } from '@/lib/session';

/**
 * Confort de lecture : des PRÉFÉRENCES, pas une donnée sur l'enfant.
 *
 * Ce que l'on écrit ici — taille, interligne, espacement, vitesse de lecture —
 * ne dit rien de la personne. La règle du projet reste prénom + niveau
 * scolaire, et elle n'est pas entamée : savoir qu'un enfant lit en grand ne
 * permet pas de l'identifier, et lui éviter de refaire ses réglages à chaque
 * texte est exactement ce que le produit doit faire.
 *
 * LES BORNES ONT QUITTÉ CE FICHIER (déplacement S1, ADR 0059). Elles vivaient
 * ici en cinq `clamp`, avec la liste des polices : donc dans un client sur
 * trois. `set_reading_preferences` les tient maintenant, et c'est elle qui
 * ramène un nombre hors bornes et refuse une police hors liste.
 *
 * LE THÈME N'EST PLUS RENVOYÉ. Avant, cet écran réécrivait l'objet entier et
 * devait donc recopier le thème pour ne pas l'effacer. Ce n'est plus une
 * précaution à tenir : un argument absent laisse sa clé où elle est, et le
 * thème n'est tout simplement pas transmis.
 *
 * La RLS vérifie la filiation : une écriture sur l'enfant d'un autre compte ne
 * touche aucune ligne, et la fonction rend `null`.
 */
export async function saveReadingPreferencesAction(preferences: {
  size: number;
  line: number;
  letter: number;
  rate: number;
  font: string;
}): Promise<void> {
  const { client, userId } = await requireOnboardedParent();
  const childId = await getActiveChildId(userId);
  if (!childId) return;

  const { error } = await client.rpc('set_reading_preferences', {
    p_child_id: childId,
    p_size: preferences.size,
    p_line: preferences.line,
    p_letter: preferences.letter,
    p_rate: preferences.rate,
    p_font: preferences.font,
  });

  // Même raisonnement que pour l'avancement de lecture, plus bas : régler un
  // curseur est un geste de confort au milieu d'une lecture, pas le but de
  // l'enfant. L'échec reste visible côté serveur.
  if (error) {
    console.error(`Préférences de lecture non enregistrées : ${error.message}`);
  }
}

/**
 * NOTER UNE PAGE LUE.
 *
 * Tout le travail est en base : `record_reading_progress` vérifie la filiation,
 * compte les pages à partir de la RESSOURCE (jamais à partir de ce que dit le
 * client), refuse une page hors de la ressource et pose les dates sur l'heure
 * applicative. Cette action ne fait que transmettre — et avaler l'échec.
 *
 * POURQUOI AVALER L'ÉCHEC : noter une page est un effet de bord de la lecture,
 * pas le but de l'enfant. Une barre d'avancement qui ne bouge pas est un petit
 * défaut ; une page de lecture qui affiche une erreur au milieu d'un texte est
 * une interruption. L'échec reste visible côté serveur.
 */
export async function recordReadingProgressAction(
  resourceType: 'text' | 'lesson',
  resourceId: string,
  page: number,
): Promise<void> {
  const { client, userId, state } = await requireOnboardedParent();
  const childId = await getActiveChildId(userId);
  if (!childId) return;

  const locale = await getLocale(state.locale);

  const { error } = await client.rpc('record_reading_progress', {
    p_child_id: childId,
    p_resource_type: resourceType,
    p_resource_id: resourceId,
    p_page: Math.max(1, Math.trunc(page)),
    p_lang: locale,
  });

  if (error) {
    console.error(`Avancement de lecture non enregistré : ${error.message}`);
  }
}
