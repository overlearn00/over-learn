import Link from 'next/link';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';
import { signUpAction } from '@/app/auth/actions';

export const dynamic = 'force-dynamic';

export default async function SignUpPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell client={client} locale={locale} narrow t={t}>
      <h1>{t('auth.signUp.title')}</h1>
      <p className="ol-prose">{t('auth.signUp.intro')}</p>

      <FormStatus errorKey={e} t={t} />

      <form action={signUpAction} className="ol-stack ol-stack--tight">
        <Field
          autoComplete="email"
          autoFocus
          inputMode="email"
          label={t('common.email')}
          name="email"
          type="email"
        />
        <Field
          autoComplete="new-password"
          hint={t('common.passwordHint')}
          label={t('common.password')}
          minLength={10}
          name="password"
          type="password"
        />
        <Submit label={t('auth.signUp.submit')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link href="/connexion">{t('auth.signUp.haveAccount')}</Link>
        <Link href="/mentions/cgu">{t('legal.terms.link')}</Link>
        <Link href="/mentions/confidentialite">{t('legal.privacy.link')}</Link>
      </nav>
    </Shell>
  );
}
