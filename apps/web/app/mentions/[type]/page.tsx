import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { formatDate } from '@over-learn/i18n';
import { Shell } from '@/components/shell';
import { getPage } from '@/lib/i18n';
import { pageMetadata } from '@/lib/metadata';
import { getOptionalUser } from '@/lib/session';

/**
 * CGU et politique de confidentialité, lues depuis `legal_documents`.
 *
 * Accessible SANS compte : on ne peut pas demander à quelqu'un d'accepter un
 * texte qu'il ne peut lire qu'après s'être inscrit. La politique RLS ne montre
 * que les versions publiées, brouillons exclus, même à un visiteur anonyme.
 */
export const dynamic = 'force-dynamic';

/** Les URL sont en français ; la base, elle, parle en types fermés. */
const SLUGS: Record<string, 'terms' | 'privacy'> = {
  cgu: 'terms',
  confidentialite: 'privacy',
};

/**
 * Rendu minimal du corps : « ## » devient un titre de niveau 2, le reste un
 * paragraphe. Pas de bibliothèque Markdown : ce texte est écrit par
 * l'administration, pas par un inconnu, mais l'injecter en HTML brut
 * (`dangerouslySetInnerHTML`) ouvrirait une porte qu'on n'a aucune raison
 * d'ouvrir. Tout passe donc par du texte, échappé par React.
 */
function renderBody(body: string) {
  return body
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line.length > 0)
    .map((line, index) => {
      const key = `${index}-${line.slice(0, 12)}`;
      if (line.startsWith('## ')) return <h2 key={key}>{line.slice(3)}</h2>;
      if (line.startsWith('# ')) return <h2 key={key}>{line.slice(2)}</h2>;
      return (
        <p className="ol-prose" key={key}>
          {line.replaceAll('**', '')}
        </p>
      );
    });
}

/**
 * LE TITRE DU DOCUMENT.
 *
 * Il ne vient pas d'une clé `ui_strings` comme ailleurs : le titre de la page
 * est celui du texte légal lui-même, écrit dans `legal_documents`. Une CGU
 * renommée renomme donc l'onglet, sans qu'on ait à y penser.
 *
 * Un type inconnu ou un document absent ne rendent rien de particulier : le
 * repli est le nom du produit, posé par `pageMetadata` sans clé. L'écran, lui,
 * répondra 404 — ce n'est pas au titre de le décider.
 */
export async function generateMetadata({
  params,
}: {
  params: Promise<{ type: string }>;
}): Promise<Metadata> {
  const { type } = await params;
  const docType = SLUGS[type];
  if (!docType) return pageMetadata();

  const { client } = await getOptionalUser();
  const { locale } = await getPage(client);

  const { data } = await client
    .from('legal_documents')
    .select('title')
    .eq('doc_type', docType)
    .order('published_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  const title = (data?.title ?? null) as Record<string, string> | null;
  const label = title?.[locale] ?? title?.fr ?? '';
  if (label === '') return pageMetadata();

  const { t } = await getPage(client);
  return { title: `${label} · ${t('app.name')}` };
}

export default async function LegalPage({ params }: { params: Promise<{ type: string }> }) {
  const { type } = await params;
  const docType = SLUGS[type];
  if (!docType) notFound();

  const { client, userId } = await getOptionalUser();
  const { locale, t } = await getPage(client);

  const { data } = await client
    .from('legal_documents')
    .select('version, title, body, published_at')
    .eq('doc_type', docType)
    .order('published_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (!data) notFound();

  const title = data.title as Record<string, string>;
  const body = data.body as Record<string, string>;

  return (
    <Shell client={client} locale={locale} narrow signedIn={Boolean(userId)} t={t}>
      <h1>{title[locale] ?? title.fr ?? ''}</h1>
      <p className="ol-muted">
        {data.published_at
          ? t('legal.publishedOn', {
              version: data.version,
              date: formatDate(data.published_at, locale),
            })
          : t('consent.version', { version: data.version })}
      </p>
      <div className="ol-stack ol-stack--tight">{renderBody(body[locale] ?? body.fr ?? '')}</div>
    </Shell>
  );
}
