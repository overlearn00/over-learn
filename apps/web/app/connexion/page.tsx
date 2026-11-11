import type { Metadata } from 'next';
import Link from 'next/link';
import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';
import { pageMetadata } from '@/lib/metadata';
import { signInAction } from '@/app/auth/actions';

export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('auth.signIn.title');
}

export default async function SignInPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string; next?: string }>;
}) {
  const { e, ok, next } = await searchParams;
  const { client } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const settings = await getSiteSettings(client);

  return (
    <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow t={t}>
      <h1>{t('auth.signIn.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <form action={signInAction} className="ol-stack ol-stack--tight">
        <input name="next" type="hidden" value={next ? internalPath(next, '') : ''} />
        <Field
          autoComplete="email"
          autoFocus
          inputMode="email"
          label={t('common.email')}
          name="email"
          type="email"
        />
        <Field
          autoComplete="current-password"
          label={t('common.password')}
          name="password"
          type="password"
        />
        <Submit label={t('auth.signIn.submit')} variant="accent" />
      </form>

      <nav className="ol-row">
        {/* « Pas encore de compte ? En créer un » mène à une porte close tant
            que l'inscription est fermée. On propose alors la démonstration,
            qui est la vraie destination du moment. */}
        {settings.signUpOpen ? (
          <Link href="/inscription">{t('auth.signIn.noAccount')}</Link>
        ) : (
          <Link href="/demo">{t('auth.signIn.tryDemo')}</Link>
        )}
        <Link href="/mot-de-passe-oublie">{t('auth.signIn.forgotPassword')}</Link>
      </nav>
    </Shell>
  );
}
