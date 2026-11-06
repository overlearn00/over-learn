import Link from 'next/link';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import { requireOnboardedParent } from '@/lib/session';
import { verifyPinAction } from '@/app/espace-parent/code/actions';

/**
 * PORTE DU CODE PARENTAL. Elle protège l'espace parent et la sortie du mode
 * enfant.
 *
 * Ce n'est pas une barrière de sécurité au sens de la RLS : les données
 * derrière cette porte sont celles du parent lui-même, et la session est la
 * sienne. C'est une barrière d'USAGE, contre l'enfant qui a le téléphone. Elle
 * tient parce que le comptage des échecs et le verrouillage (OL001) sont en
 * base : recharger la page ne remet rien à zéro.
 */
export const dynamic = 'force-dynamic';

export default async function PinGatePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; next?: string }>;
}) {
  const { e, next } = await searchParams;
  const { client, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  // L'action revérifie de toute façon, mais autant ne pas réafficher dans un
  // champ caché une destination qu'on sait déjà mauvaise.
  const target = internalPath(next, '/espace-parent');

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('pin.gate.title')}</h1>
      <p className="ol-prose">{t('pin.gate.intro')}</p>

      <FormStatus errorKey={e} t={t} />

      <form action={verifyPinAction} className="ol-stack ol-stack--tight">
        <input name="next" type="hidden" value={target} />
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
        <Submit label={t('pin.gate.submit')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link href="/espace-parent/code/oublie">{t('pin.gate.forgot')}</Link>
        <Link href="/qui-joue">{t('children.picker.title')}</Link>
      </nav>
    </Shell>
  );
}
