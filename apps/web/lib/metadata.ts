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
/**
 * LES ICÔNES DU DOCUMENT (lot O1, « la bulle qui parle »).
 *
 * Elles sont posées ICI, sur la racine, et pas page par page : une favicon est
 * une propriété du site, pas d'un écran. Les fichiers vivent dans
 * `apps/web/public/` et sont GÉNÉRÉS depuis les tokens
 * (`packages/brand/scripts/build.mjs`) — la barrière `check-logo-tokens.mjs`
 * échoue si l'un d'eux cesse de correspondre à la palette.
 *
 * `favicon.svg` d'abord : un navigateur qui sait lire le SVG le préfère, et le
 * dessin reste net à n'importe quelle densité d'écran. `favicon.ico` reste là
 * pour les navigateurs qui ne lisent pas le SVG, et parce que certains agents
 * vont chercher `/favicon.ico` sans regarder le document.
 *
 * Aucun texte ici : un `<link rel="icon">` ne porte pas de libellé, donc la
 * règle « rien en dur » n'est pas en jeu — ce sont des chemins de fichiers.
 */
const ICONES: Metadata['icons'] = {
  icon: [
    { url: '/favicon.svg', type: 'image/svg+xml' },
    { url: '/favicon.ico', sizes: '16x16 32x32 48x48' },
    { url: '/icon-192.png', type: 'image/png', sizes: '192x192' },
    { url: '/icon-512.png', type: 'image/png', sizes: '512x512' },
  ],
  apple: [{ url: '/apple-touch-icon.png', sizes: '180x180' }],
};

export async function pageMetadata(key?: string): Promise<Metadata> {
  // Le client ANONYME suffit : `ui_strings` est lisible sans compte (un
  // libellé s'affiche avant toute connexion), et un titre ne doit jamais
  // dépendre de la session — il est posé avant que la page ne décide quoi que
  // ce soit.
  const { client } = await getOptionalUser();
  const { t } = await getPage(client);

  const product = t('app.name');
  if (!key) return { title: product, icons: ICONES };

  // Une clé absente rend une chaîne VIDE (jamais la clé brute à l'écran, règle
  // du projet) : le titre retombe alors sur le nom du produit.
  const label = t(key);
  return { title: label === '' ? product : `${label} · ${product}`, icons: ICONES };
}
