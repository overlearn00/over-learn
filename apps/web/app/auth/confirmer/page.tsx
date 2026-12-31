import Link from 'next/link';
import { redirect } from 'next/navigation';
import { cancelLinkAction, continueLinkAction } from '@/app/auth/confirmer/actions';
import { AuthPanel } from '@/components/auth-panel';
import { Shell } from '@/components/shell';
import { FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { readPendingLink } from '@/lib/pending-link';
import { getOptionalUser } from '@/lib/session';

/**
 * « OUVRIR CE COMPTE ? » — entre le lien reçu et la session (ADR 0096).
 *
 * L'adresse du compte est montrée AVANT que quoi que ce soit ne change sur cet
 * appareil. Annuler laisse tout en place, y compris la session d'un autre
 * compte. L'écran est public : la personne qui suit son lien n'a souvent encore
 * aucune session ici.
 */
export const dynamic = 'force-dynamic';

export default async function ConfirmLinkPage({
  searchParams,
}: {
  searchParams: Promise<{ ok?: string }>;
}) {
  const { ok } = await searchParams;
  const pending = await readPendingLink();
  if (!pending && !ok) redirect('/connexion?e=auth.confirm.failed');

  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  return (
    <Shell
      brandPanel={<AuthPanel t={t} />}
      client={client}
      locale={locale}
      narrow
      signedIn={Boolean(userId)}
      t={t}
    >
      {pending ? (
        <>
          <h1>{t('auth.link.title')}</h1>
          <p className="ol-prose ol-address">{t('auth.link.body', { email: pending.email })}</p>
          {userId && userId !== pending.userId ? (
            <p className="ol-alert ol-alert--info">{t('auth.link.replaces')}</p>
          ) : null}
          <p className="ol-prose">{t('auth.link.check')}</p>
          <div className="ol-row">
            <form action={continueLinkAction}>
              <input name="ref" type="hidden" value={pending.ref} />
              <Submit label={t('common.continue')} variant="accent" />
            </form>
            <form action={cancelLinkAction}>
              <input name="ref" type="hidden" value={pending.ref} />
              <Submit label={t('common.cancel')} />
            </form>
          </div>
        </>
      ) : (
        <>
          <h1>{t('auth.link.cancelled.title')}</h1>
          <FormStatus successKey={ok} t={t} />
          <nav className="ol-row">
            <Link className="ol-button" href="/mot-de-passe-oublie">
              {t('auth.link.again')}
            </Link>
            <Link href="/">{t('app.name')}</Link>
          </nav>
        </>
      )}
    </Shell>
  );
}
