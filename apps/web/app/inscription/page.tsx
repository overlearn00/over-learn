import type { Metadata } from 'next';
import Link from 'next/link';
import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getOptionalUser } from '@/lib/session';
import { getSiteSettings } from '@/lib/site';
import { pageMetadata } from '@/lib/metadata';
import { signUpAction } from '@/app/auth/actions';

export const dynamic = 'force-dynamic';

/** Le titre du document, depuis `ui_strings` (phase G). */
export async function generateMetadata(): Promise<Metadata> {
  return pageMetadata('auth.signUp.title');
}

export default async function SignUpPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client } = await getOptionalUser();
  const { locale, t } = await getPage(client);
  const settings = await getSiteSettings(client);

  /*
   * INSCRIPTION FERMÉE : on le dit, on ne cache pas la page.
   *
   * Cacher l'écran (un 404) ferait croire à une adresse morte, et ne
   * fermerait rien du tout : la VRAIE fermeture est l'interrupteur
   * d'authentification du projet Supabase. Celui-ci décide seulement de ce
   * que le site raconte — et ce qu'il raconte ici, c'est pourquoi, et par où
   * passer en attendant.
   *
   * La zone de message est là aussi : quand quelqu'un arrive ici APRÈS que
   * GoTrue a refusé son inscription, il doit lire pourquoi son envoi n'est pas
   * passé, et pas seulement une page qui a changé sous ses yeux.
   */
  if (!settings.signUpOpen) {
    return (
      <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow t={t}>
        <h1>{t('signup.closed.title')}</h1>

        <FormStatus errorKey={e} t={t} />

        <p className="ol-prose">{t('signup.closed.body')}</p>
        <nav className="ol-row">
          <Link className="ol-button ol-button--accent" href="/demo">
            {t('site.cta.demo')}
          </Link>
          <Link href="/connexion">{t('auth.signUp.haveAccount')}</Link>
        </nav>
      </Shell>
    );
  }

  return (
    <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow t={t}>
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
        <Submit label={t('auth.signUp.submit')} variant="accent" />
      </form>

      <nav className="ol-row">
        <Link href="/connexion">{t('auth.signUp.haveAccount')}</Link>
        <Link href="/mentions/cgu">{t('legal.terms.link')}</Link>
        <Link href="/mentions/confidentialite">{t('legal.privacy.link')}</Link>
      </nav>
    </Shell>
  );
}
