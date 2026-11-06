import Link from 'next/link';
import { createAnonClient } from '@over-learn/db';
import { createServerTranslator, DEFAULT_LOCALE } from '@over-learn/i18n';

/**
 * Page d'accueil volontairement nue : la phase 0 ne livre pas d'écran produit.
 * Elle sert uniquement à montrer que les textes viennent bien de la base.
 */
// Lecture de la base à chaque requête : aucun prérendu au build, sinon le
// build exigerait une base joignable et figerait les textes.
export const dynamic = 'force-dynamic';

export default async function HomePage() {
  const t = await createServerTranslator(createAnonClient(), DEFAULT_LOCALE);

  return (
    <main style={{ padding: 'var(--spacing-page-gutter)' }}>
      <h1>{t('app.name')}</h1>
      <p className="ol-reading">{t('foundations.intro')}</p>
      <Link href="/foundations">{t('foundations.title')}</Link>
    </main>
  );
}
