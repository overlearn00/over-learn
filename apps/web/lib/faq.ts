import type { SupabaseClient } from '@over-learn/db';
import { DEFAULT_LOCALE, type Locale } from '@over-learn/i18n';
import type { ContentStatus } from '@/lib/admin';

/**
 * LES QUESTIONS FRÉQUENTES DU SITE PUBLIC.
 *
 * Jusqu'à la phase F, c'étaient douze clés `ui_strings` et une liste de
 * numéros écrite dans la page d'accueil : Aïda ne pouvait ni en ajouter une
 * septième, ni les réordonner. Elles vivent maintenant dans `faq_items`, avec
 * un ordre et un statut.
 *
 * Aucun filtre sur le statut n'est écrit ici, et c'est le motif habituel du
 * projet : la politique `faq_items_read_published` ne rend que le publié à un
 * visiteur, et `faq_items_read_staff` rend tout à l'équipe. La MÊME requête
 * dit donc la vérité des deux côtés — et un oubli de filtre dans un écran ne
 * peut pas publier un brouillon.
 */

export interface FaqItem {
  id: string;
  question: Record<string, string>;
  answer: Record<string, string>;
  sortOrder: number;
  status: ContentStatus;
}

function toFaqItem(row: {
  id: string;
  question: unknown;
  answer: unknown;
  sort_order: number;
  status: ContentStatus;
}): FaqItem {
  return {
    id: row.id,
    question: (row.question as Record<string, string> | null) ?? {},
    answer: (row.answer as Record<string, string> | null) ?? {},
    sortOrder: row.sort_order,
    status: row.status,
  };
}

/** Le texte d'une langue, avec repli sur le français — jamais une clé vide. */
export function faqText(byLang: Record<string, string>, locale: Locale): string {
  return byLang[locale] ?? byLang[DEFAULT_LOCALE] ?? '';
}

/**
 * Les questions, dans leur ordre d'affichage.
 *
 * `id` départage les rangs égaux, exactement comme `move_faq_item` en base :
 * si les deux tris divergeaient, « monter » déplacerait une autre ligne que
 * celle qu'on voit au-dessus.
 */
export async function listFaqItems(client: SupabaseClient): Promise<FaqItem[]> {
  const { data } = await client
    .from('faq_items')
    .select('id, question, answer, sort_order, status')
    .order('sort_order')
    .order('id');

  return (data ?? []).map(toFaqItem);
}

export async function getFaqItem(client: SupabaseClient, id: string): Promise<FaqItem | null> {
  const { data } = await client
    .from('faq_items')
    .select('id, question, answer, sort_order, status')
    .eq('id', id)
    .maybeSingle();

  return data ? toFaqItem(data) : null;
}

/**
 * Les questions PUBLIÉES, pour la page d'accueil.
 *
 * Le filtre est écrit en plus de la politique, et ce n'est pas une ceinture de
 * sécurité inutile : l'équipe éditoriale visite aussi le site public, et la
 * politique `faq_items_read_staff` lui rendrait ses brouillons au milieu des
 * questions des visiteurs. Elle verrait une page que personne d'autre ne voit.
 */
export async function listPublishedFaq(client: SupabaseClient): Promise<FaqItem[]> {
  const { data } = await client
    .from('faq_items')
    .select('id, question, answer, sort_order, status')
    .eq('status', 'published')
    .order('sort_order')
    .order('id');

  return (data ?? []).map(toFaqItem);
}
