import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { requirePasswordLink } from '@/lib/session';
import { updatePasswordAction } from '@/app/auth/actions';

/**
 * Nouveau mot de passe après un lien de réinitialisation, ou premier mot de
 * passe après une invitation d'équipe. La page exige la session que le lien
 * vient d'ouvrir ET la preuve de ce lien : voir `requirePasswordLink`. Un
 * parent déjà connecté change son mot de passe dans ses réglages.
 */
export const dynamic = 'force-dynamic';

export default async function NewPasswordPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requirePasswordLink();
  const { locale, t } = await getPage(client, state.locale);

  return (
    <Shell brandPanel={<AuthPanel t={t} />} client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('auth.reset.update.title')}</h1>

      <FormStatus errorKey={e} t={t} />

      <form action={updatePasswordAction} className="ol-stack ol-stack--tight">
        <Field
          autoComplete="new-password"
          autoFocus
          hint={t('common.passwordHint')}
          label={t('common.password')}
          minLength={10}
          name="password"
          type="password"
        />
        <Field
          autoComplete="new-password"
          label={t('auth.reset.update.confirm')}
          minLength={10}
          name="password_confirmation"
          type="password"
        />
        <Submit label={t('auth.reset.update.submit')} variant="accent" />
      </form>
    </Shell>
  );
}
