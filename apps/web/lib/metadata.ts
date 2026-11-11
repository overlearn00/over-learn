import type { Metadata } from 'next';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';

/**
 * LE TITRE DU DOCUMENT, DEPUIS `ui_strings`.
 *
 * Trouvé par Lighthouse à la phase G : AUCUNE page n'avait de `<title>`. La
 * racine posait `title: { absolute: '' }` avec le commentaire « chaque page
 * pose son titre depuis ui_strings » — et aucune page ne le faisait. Le
 * document sortait donc sans titre.
 *
 * Ce que cela coûte, et ce n'est pas qu'une note : un lecteur d'écran annonce
 * le titre du document à chaque navigation (c'est souvent la SEULE chose
 * annoncée), un onglet de navigateur n'a plus de nom, et un lien partagé
 * s'affiche nu.
 *
 * Le titre reste du texte de la base : la clé est passée par l'écran, la
 * phrase vient de `ui_strings`. Un écran sans clé prend le nom du produit, ce
 * qui est juste et jamais vide.
 */
export async function pageMetadata(key?: string): Promise<Metadata> {
  // Le client ANONYME suffit : `ui_strings` est lisible sans compte (un
  // libellé s'affiche avant toute connexion), et un titre ne doit jamais
  // dépendre de la session — il est posé avant que la page ne décide quoi que
  // ce soit.
  const { client } = await getOptionalUser();
  const { t } = await getPage(client);

  const product = t('app.name');
  if (!key) return { title: product };

  // Une clé absente rend une chaîne VIDE (jamais la clé brute à l'écran, règle
  // du projet) : le titre retombe alors sur le nom du produit.
  const label = t(key);
  return { title: label === '' ? product : `${label} · ${product}` };
}
