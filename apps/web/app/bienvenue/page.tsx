import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Checkbox, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { requireConsentingParent } from '@/lib/session';
import { recordConsentAction } from '@/app/bienvenue/actions';

/**
 * PORTE DE CONSENTEMENT. Premier écran après la première connexion : rien
 * d'autre n'est atteignable avant l'acceptation des deux textes.
 *
 * Les cases ne sont pas cochées d'avance, et il y en a deux : les CGU et le
 * traitement des données de l'enfant ne sont pas le même accord, et un
 * consentement groupé ne vaut rien devant la CNIL.
 *
 * Les versions acceptées sont transmises en champs cachés et RE-VÉRIFIÉES par
 * la base : si une nouvelle version est publiée pendant que la page est
 * ouverte, l'enregistrement est refusé (OL005) au lieu de tracer un accord sur
 * un texte que personne n'a lu.
 */
export const dynamic = 'force-dynamic';

export default async function ConsentPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string }>;
}) {
  const { e } = await searchParams;
  const { client, state } = await requireConsentingParent();
  const { locale, t } = await getPage(client, state.locale);

  // Déjà à jour : on ne fait pas re-signer quelqu'un pour rien.
  if (!state.needs_consent) redirect('/apres-connexion');

  const { data: documents } = await client
    .from('legal_documents')
    .select('doc_type, version, title')
    .in('version', [state.terms_version ?? '', state.privacy_version ?? '']);

  const titleOf = (docType: 'terms' | 'privacy') => {
    const found = (documents ?? []).find((row) => row.doc_type === docType);
    const title = found?.title as Record<string, string> | undefined;
    return title?.[locale] ?? title?.fr ?? '';
  };

  // Un consentement existe déjà, mais sur d'anciennes versions : on le dit.
  const isRenewal = state.children_count > 0;

  return (
    <Shell client={client} locale={locale} narrow signedIn t={t}>
      <h1>{t('consent.title')}</h1>
      <p className="ol-prose">{t('consent.intro')}</p>

      {isRenewal ? <p className="ol-alert ol-alert--info">{t('consent.updated.notice')}</p> : null}

      <FormStatus errorKey={e} t={t} />

      <form action={recordConsentAction} className="ol-stack">
        <input name="terms_version" type="hidden" value={state.terms_version ?? ''} />
        <input name="privacy_version" type="hidden" value={state.privacy_version ?? ''} />

        <div className="ol-stack ol-stack--tight">
          <Checkbox label={t('consent.accept.terms')} name="terms" />
          <Link href="/mentions/cgu" target="_blank">
            {t('consent.read', { title: titleOf('terms') })}
          </Link>
        </div>

        <div className="ol-stack ol-stack--tight">
          <Checkbox label={t('consent.accept.privacy')} name="privacy" />
          <Link href="/mentions/confidentialite" target="_blank">
            {t('consent.read', { title: titleOf('privacy') })}
          </Link>
        </div>

        <p className="ol-muted">
          {t('consent.version', {
            version: `${state.terms_version ?? ''} / ${state.privacy_version ?? ''}`,
          })}
        </p>

        <Submit label={t('consent.submit')} variant="primary" />
      </form>
    </Shell>
  );
}
