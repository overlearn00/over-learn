import Link from 'next/link';
import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';

/**
 * Après l'inscription : le compte existe, mais l'adresse n'est pas confirmée,
 * donc il n'y a pas de session. On dit simplement où regarder.
 */
export const dynamic = 'force-dynamic';

export default async function CheckEmailPage({
  searchParams,
}: {
  searchParams: Promise<{ email?: string }>;
}) {
  const { email } = await searchParams;
  const { client } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow t={t}>
      <h1>{t('auth.confirm.title')}</h1>
      <p className="ol-prose">{t('auth.confirm.body', { email: email ?? '' })}</p>
      <nav className="ol-row">
        <Link href="/connexion">{t('auth.signIn.title')}</Link>
      </nav>
    </Shell>
  );
}
