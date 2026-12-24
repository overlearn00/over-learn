import Link from 'next/link';
import { Shell } from '@/components/shell';
import { Field, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { internalPath } from '@/lib/safe-next';
import { getActiveChildId, isChildLockEngaged, requireOnboardedParent } from '@/lib/session';
import { verifyPinAction } from '@/app/espace-parent/code/actions';

/**
 * PORTE DU CODE PARENTAL. Elle protège l'espace parent, la sortie du mode
 * enfant et le changement d'enfant.
 *
 * Ce n'est pas une barrière de sécurité au sens de la RLS : les données
 * derrière cette porte sont celles du parent lui-même, et la session est la
 * sienne. C'est une barrière d'USAGE, contre l'enfant qui a le téléphone. Elle
 * tient parce que le comptage des échecs et le verrouillage (OL001) sont en
 * base : recharger la page ne remet rien à zéro.
 *
 * L'ÉCRAN DIT POURQUOI IL EST LÀ (phase E du plan design v2). Il apparaît dans
 * des situations différentes — un enfant vient d'utiliser l'appareil, trente
 * minutes sont passées, on demande l'administration — et un écran muet qui
 * redemande un code passe pour un bug. Deux lignes, donc : où l'on va, et
 * pourquoi le code est demandé. Rien n'est inventé : la destination vient de
 * `next`, la raison du marqueur signé « mode enfant engagé ».
 */
export const dynamic = 'force-dynamic';

export default async function PinGatePage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; next?: string }>;
}) {
  const { e, next } = await searchParams;
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  // L'action revérifie de toute façon, mais autant ne pas réafficher dans un
  // champ caché une destination qu'on sait déjà mauvaise.
  const target = internalPath(next, '/espace-parent');

  // Où l'on va, et pourquoi le code est demandé.
  const contextKey =
    target === '/admin' || target.startsWith('/admin/')
      ? 'pin.gate.context.admin'
      : target === '/qui-joue'
        ? 'child.switch'
        : 'pin.gate.context.parent';
  const [childModeUsed, activeChild] = await Promise.all([
    isChildLockEngaged(userId),
    getActiveChildId(userId),
  ]);

  return (
    <Shell locked client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('pin.gate.title')}</h1>
      <p className="ol-prose">{t('pin.gate.intro')}</p>

      <div className="ol-panel ol-stack ol-stack--tight">
        <p className="ol-prose">{t(contextKey)}</p>
        <p className="ol-card-meta">
          {t(childModeUsed ? 'pin.gate.why.childMode' : 'pin.gate.why.time')}
        </p>
      </div>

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
        {/* L'enfant qui est arrivé ici par erreur repart d'où il venait : son
            profil est encore choisi, il n'a rien à refaire. « Qui joue ? »
            n'est proposé que si aucun enfant n'a la main : sinon il est
            derrière cette même porte, et le lien y ramènerait. */}
        {activeChild ? (
          <Link href="/enfant">{t('pin.gate.backToChild')}</Link>
        ) : childModeUsed ? null : (
          <Link href="/qui-joue">{t('children.picker.title')}</Link>
        )}
      </nav>
    </Shell>
  );
}
