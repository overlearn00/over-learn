import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { requireParent } from '@/lib/session';
import { createPinAction } from '@/app/bienvenue/actions';

/**
 * Création OBLIGATOIRE du code parental, juste après le consentement.
 *
 * Pourquoi obligatoire : les enfants jouent dans la session de leur parent.
 * Sans code, l'espace parent (suivi, abonnement, suppression du compte) est
 * à un clic de n'importe quel enfant. La base applique la même règle : un
 * profil enfant ne peut pas être créé tant que le code n'existe pas (OL006).
 */
export const dynamic = 'force-dynamic';

export default async function CreatePinPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requireParent();
  const { locale, t } = await getPage(client, state.locale);

  if (state.needs_consent) redirect('/bienvenue');
  if (!state.needs_pin) redirect('/apres-connexion');

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('onboarding.pin.title')}</h1>
      <p className="ol-prose">{t('onboarding.pin.intro')}</p>

      <FormStatus errorKey={e} t={t} />

      <form action={createPinAction} className="ol-stack ol-stack--tight">
        <Field
          autoComplete="off"
          autoFocus
          inputMode="numeric"
          label={t('onboarding.pin.field')}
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
        <Submit label={t('onboarding.pin.submit')} variant="primary" />
      </form>
    </Shell>
  );
}
