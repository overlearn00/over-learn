import Link from 'next/link';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { requireUnlockedParent } from '@/lib/session';
import { changePinAction } from '@/app/espace-parent/code/actions';

/**
 * Changer le code parental. Le code ACTUEL est exigé, et cette exigence est
 * dans la base (`set_parent_pin`) : sans elle, un enfant déjà entré dans
 * l'espace parent remplacerait le code par le sien.
 */
export const dynamic = 'force-dynamic';

export default async function ChangePinPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requireUnlockedParent('/espace-parent/code');
  const { locale, t } = await getPage(client, state.locale);

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('pin.change.title')}</h1>

      <FormStatus errorKey={e} t={t} />

      <form action={changePinAction} className="ol-stack ol-stack--tight">
        <Field
          autoComplete="off"
          autoFocus
          inputMode="numeric"
          label={t('pin.change.current')}
          maxLength={6}
          minLength={4}
          name="current_pin"
          pattern="[0-9]{4,6}"
          type="password"
        />
        <Field
          autoComplete="off"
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
        <Submit label={t('pin.change.submit')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link href="/espace-parent/code/oublie">{t('pin.gate.forgot')}</Link>
        <Link href="/espace-parent/reglages">{t('common.back')}</Link>
      </nav>
    </Shell>
  );
}
