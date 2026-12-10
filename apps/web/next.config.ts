import type { NextConfig } from 'next';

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
};

export default nextConfig;
