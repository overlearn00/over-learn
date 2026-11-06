import Link from 'next/link';
import { Shell } from '@/components/shell';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';

/** Page introuvable. Même ici, pas de texte en dur : la clé vient de la base. */
export const dynamic = 'force-dynamic';

export default async function NotFoundPage() {
  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell client={client} locale={locale} narrow signedIn={Boolean(userId)} t={t}>
      <h1>{t('error.notFound')}</h1>
      <nav className="ol-row">
        <Link href="/">{t('app.name')}</Link>
      </nav>
    </Shell>
  );
}
