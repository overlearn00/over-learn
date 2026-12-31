import Link from 'next/link';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { isParentUnlocked, requireOnboardedParent } from '@/lib/session';
import { resetPinAction } from '@/app/espace-parent/code/actions';
import { signOutForFreshLoginAction } from '@/app/espace-parent/reglages/actions';

/**
 * CODE PARENTAL OUBLIÉ.
 *
 * Cette page est volontairement accessible SANS le code (sinon la sortie de
 * secours n'en serait pas une), mais la base n'acceptera la réinitialisation
 * que si la connexion par mot de passe a moins de cinq minutes, et l'action que
 * si aucun enfant n'a pris la main depuis cette connexion. Le formulaire
 * de reconnexion est donc juste en dessous : c'est GoTrue qui vérifie le mot de
 * passe, jamais nous.
 *
 * On affiche l'âge de la connexion plutôt que de laisser le parent deviner
 * pourquoi on lui répond non.
 */
export const dynamic = 'force-dynamic';

const FRESH_LOGIN_SECONDS = 300;

export default async function ForgotPinPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  const { data: pinState } = await client.rpc('parent_pin_state');
  const loginAge = (pinState as { login_age_seconds: number | null } | null)?.login_age_seconds;
  const isFresh =
    typeof loginAge === 'number' &&
    loginAge <= FRESH_LOGIN_SECONDS &&
    (await isParentUnlocked(userId));

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('pin.reset.title')}</h1>
      <p className="ol-prose">{t('pin.reset.intro')}</p>

      <FormStatus errorKey={e} t={t} />

      {isFresh ? (
        <form action={resetPinAction} className="ol-stack ol-stack--tight">
          <Field
            autoComplete="off"
            autoFocus
            inputMode="numeric"
            label={t('pin.change.new')}
            maxLength={6}
            minLength={4}
            name="pin"
            pattern="[0-9]{4,6}"
            type="password"
          />
          <Field
            autoComplete="off"
            inputMode="numeric"
            label={t('onboarding.pin.confirmField')}
            maxLength={6}
            minLength={4}
            name="pin_confirmation"
            pattern="[0-9]{4,6}"
            type="password"
          />
          <Submit label={t('pin.reset.submit')} variant="primary" />
        </form>
      ) : (
        <div className="ol-stack ol-stack--tight">
          <p className="ol-alert ol-alert--info">{t('error.OL004')}</p>
          <form action={signOutForFreshLoginAction}>
            <input name="next" type="hidden" value="/espace-parent/code/oublie" />
            <Submit label={t('settings.delete.freshLogin')} variant="primary" />
          </form>
        </div>
      )}

      <nav className="ol-row">
        <Link href="/espace-parent/verrou">{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
