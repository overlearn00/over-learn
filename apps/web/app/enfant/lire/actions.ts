'use server';

import { DEFAULT_READING_PREFERENCES, isReadingFont } from '@/lib/reading';
import { resolveTheme } from '@/lib/theme';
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
 * La RLS vérifie la filiation : une écriture sur l'enfant d'un autre compte ne
 * touche aucune ligne.
 */
export async function saveReadingPreferencesAction(preferences: {
  size: number;
  line: number;
  letter: number;
  rate: number;
  font: string;
  theme?: string;
}): Promise<void> {
  const { client, userId } = await requireOnboardedParent();
  const childId = await getActiveChildId(userId);
  if (!childId) return;

  // Bornes côté serveur : un client modifié pourrait envoyer n'importe quoi, et
  // une taille de texte à 400 rendrait l'écran inutilisable jusqu'à ce qu'un
  // adulte comprenne pourquoi.
  const clamp = (value: number, min: number, max: number, fallback: number): number =>
    Number.isFinite(value) ? Math.min(Math.max(value, min), max) : fallback;

  // Même raisonnement pour la police : une valeur hors liste ne doit pas être
  // écrite, sinon le panneau de lecture porterait un attribut inconnu et
  // retomberait silencieusement sur la police d'interface.
  const font = isReadingFont(preferences.font)
    ? preferences.font
    : DEFAULT_READING_PREFERENCES.font;

  await client
    .from('children')
    .update({
      reading_preferences: {
        size: clamp(preferences.size, 1, 1.6, 1),
        line: clamp(preferences.line, 1.4, 2.6, 1.8),
        letter: clamp(preferences.letter, 0, 0.12, 0),
        rate: clamp(preferences.rate, 0.5, 1.4, 1),
        font,
        // Le thème est posé par `setThemeAction`, pas par cet écran — mais il
        // vit dans le MÊME objet. L'omettre ici le ferait disparaître au
        // premier déplacement d'un curseur d'interligne.
        theme: resolveTheme(preferences.theme),
      },
    })
    .eq('id', childId);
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
