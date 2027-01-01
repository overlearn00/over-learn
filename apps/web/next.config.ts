import type { NextConfig } from 'next';

/**
 * LES EN-TÊTES DE SÉCURITÉ, sur toutes les réponses (ADR 0095).
 *
 * La politique de contenu ne dit rien des scripts, et c'est voulu : Next écrit
 * des scripts dans la page, donc `script-src` demande un jeton différent à
 * chaque requête (« nonce »), posé par le proxy — et toutes les pages rendues à
 * la demande. C'est une décision à part, pas une ligne à ajouter ici.
 *
 * `form-action` nomme Stripe parce que, sans JavaScript, le bouton du paiement
 * est un formulaire qui répond par une redirection vers `checkout.stripe.com`,
 * et que le navigateur applique cette règle à la redirection aussi. Même chose
 * pour la carte et les factures, sur `billing.stripe.com`.
 */
const CONTENT_SECURITY_POLICY = [
  "frame-ancestors 'none'",
  "base-uri 'self'",
  "object-src 'none'",
  "form-action 'self' https://checkout.stripe.com https://billing.stripe.com",
].join('; ');

const SECURITY_HEADERS = [
  { key: 'Content-Security-Policy', value: CONTENT_SECURITY_POLICY },
  // La même interdiction que `frame-ancestors`, pour les navigateurs anciens.
  { key: 'X-Frame-Options', value: 'DENY' },
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  // L'adresse complète reste chez nous : le changement de langue et de thème la
  // relit pour revenir à la bonne page. Un autre site ne voit que l'origine.
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  // Rien de tout cela n'est utilisé par le site.
  {
    key: 'Permissions-Policy',
    value: 'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
  },
];

const nextConfig: NextConfig = {
  reactStrictMode: true,
  // Les paquets du monorepo sont du TypeScript source : Next les compile.
  transpilePackages: [
    '@over-learn/brand',
    '@over-learn/db',
    '@over-learn/i18n',
    '@over-learn/design-tokens',
  ],
  // `sharp` est une bibliothèque NATIVE (libvips) : elle doit rester hors du
  // paquet compilé, sinon le binaire ne suit pas le code sur le serveur.
  serverExternalPackages: ['sharp'],
  // Aucun traceur, aucune télémétrie produit : exigence RGPD du projet.
  poweredByHeader: false,
  headers: async () => [{ source: '/:path*', headers: SECURITY_HEADERS }],
};

export default nextConfig;
