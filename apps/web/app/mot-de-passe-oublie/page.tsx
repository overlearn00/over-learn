import Link from 'next/link';
import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';
import { requestPasswordResetAction } from '@/app/auth/actions';

export const dynamic = 'force-dynamic';

export default async function ForgotPasswordPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { e, ok } = await searchParams;
  const { client } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow t={t}>
      <h1>{t('auth.reset.request.title')}</h1>
      <p className="ol-prose">{t('auth.reset.request.body')}</p>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <form action={requestPasswordResetAction} className="ol-stack ol-stack--tight">
        <Field
          autoComplete="email"
          autoFocus
          inputMode="email"
          label={t('common.email')}
          name="email"
          type="email"
        />
        <Submit label={t('auth.reset.request.submit')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link href="/connexion">{t('auth.signIn.title')}</Link>
      </nav>
    </Shell>
  );
}
