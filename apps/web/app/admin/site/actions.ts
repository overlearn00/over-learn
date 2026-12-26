'use server';

import { redirect } from 'next/navigation';
import { writeErrorKey } from '@/lib/errors';
import { listMedia } from '@/lib/media';
import { requireStaff } from '@/lib/staff';

/**
 * LE VISUEL DU BANDEAU D'ACCUEIL.
 *
 * Le réglage `site_hero_media_id` est de nature `media` : la chaîne vide
 * (« aucune image : l'accueil réel de l'élève ») ou l'identifiant d'une image.
 *
 * POURQUOI UNE ACTION À PART, et non `updateSettingAction` : cette action-là
 * refuse une valeur VIDE (« un texte non vide ») et renvoie toujours vers
 * l'écran des réglages. Or ici, vide est le défaut voulu, et l'écran de retour
 * est celui du contenu du site.
 *
 * L'image doit être PUBLIÉE. Une image en brouillon n'est pas lisible par un
 * visiteur : posée dans le bandeau, elle ne montrerait rien — et le réglage
 * accepterait pourtant son identifiant. La vérification est faite sur la liste
 * que la base rend à l'équipe, donc sur la même vérité que l'écran.
 */

const PAGE = '/admin/site';
const SETTING = 'site_hero_media_id';

export async function updateHeroMediaAction(formData: FormData): Promise<void> {
  const chosen = String(formData.get('media_id') ?? '').trim();

  // Les réglages ne s'écrivent que par un administrateur (politique
  // `app_settings_write_admin`). L'écran ne montre d'ailleurs ce formulaire
  // qu'à lui : un éditeur verrait sinon un bouton qui refuse.
  const { client } = await requireStaff(['admin'], PAGE);

  if (chosen !== '') {
    const media = await listMedia(client);
    const found = media.find((item) => item.id === chosen);
    if (!found) redirect(`${PAGE}?e=error.OL034`);
    if (found.status !== 'published') redirect(`${PAGE}?e=admin.site.error.heroDraft`);
  }

  const refusal = writeErrorKey(
    await client.from('app_settings').update({ value: chosen }).eq('key', SETTING).select('key'),
  );
  if (refusal) redirect(`${PAGE}?e=${refusal}`);

  redirect(`${PAGE}?ok=admin.saved`);
}
