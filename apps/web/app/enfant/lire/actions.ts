'use server';

import { DEFAULT_READING_PREFERENCES, READING_FONTS } from '@/components/reading-pane';
import type { ReadingFont } from '@/components/reading-pane';
import { requireOnboardedParent } from '@/lib/session';
import { getActiveChildId } from '@/lib/session';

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
  const font = (READING_FONTS as readonly string[]).includes(preferences.font)
    ? (preferences.font as ReadingFont)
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
      },
    })
    .eq('id', childId);
}
