import type { NextConfig } from 'next';

const nextConfig: NextConfig = {
  reactStrictMode: true,
  // Les paquets du monorepo sont du TypeScript source : Next les compile.
  transpilePackages: ['@over-learn/db', '@over-learn/i18n', '@over-learn/design-tokens'],
  // Aucun traceur, aucune télémétrie produit : exigence RGPD du projet.
  poweredByHeader: false,
};

export default nextConfig;
