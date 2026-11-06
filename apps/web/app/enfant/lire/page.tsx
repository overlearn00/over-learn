import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Paywall } from '@/components/paywall';
import { Shell } from '@/components/shell';
import { Card } from '@/components/ui';
import { getThemes, listTexts } from '@/lib/content';
import { getPage } from '@/lib/i18n';
import { getActiveChild, isParentUnlocked, requireOnboardedParent } from '@/lib/session';

/**
 * LISTE DES TEXTES, filtrée par thème.
 *
 * Le filtre passe par l'URL et non par un état client : un thème choisi reste
 * dans l'adresse, donc dans l'historique et dans un signet. C'est aussi ce qui
 * permet au parent de retrouver ce que son enfant lisait.
 */
export const dynamic = 'force-dynamic';

export default async function ReadListPage({
  searchParams,
}: {
  searchParams: Promise<{ theme?: string }>;
}) {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect('/enfant/entrer');

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  // Droit d'accès : la base tranche, l'écran se contente d'obéir. Les mêmes
  // fonctions refuseraient la série de toute façon, mais afficher une liste
  // d'exercices qu'on ne peut pas commencer serait une promesse en l'air.
  const { data: access } = await client.rpc('access_state');
  if ((access as { has_access?: boolean } | null)?.has_access === false) {
    return (
      <Shell childMode client={client} locale={locale} signedIn t={t}>
        <h1>{t('read.title')}</h1>
        <Paywall t={t} />
      </Shell>
    );
  }

  const { theme } = await searchParams;
  const themes = await getThemes(client, locale);
  const texts = await listTexts(client, locale, {
    levelCode: child.level_code,
    ...(theme ? { themeSlug: theme } : {}),
  });

  return (
    <Shell childMode client={client} locale={locale} signedIn t={t}>
      <h1>{t('read.title')}</h1>

      <nav aria-label={t('read.theme')} className="ol-row">
        <Link className="ol-button" href="/enfant/lire">
          {t('read.theme.all')}
        </Link>
        {themes.map((item) => (
          <Link className="ol-button" href={`/enfant/lire?theme=${item.slug}`} key={item.slug}>
            {item.label}
          </Link>
        ))}
      </nav>

      {texts.length === 0 ? (
        <Card>
          <p className="ol-muted">{t('read.empty')}</p>
        </Card>
      ) : (
        <ul className="ol-list">
          {texts.map((text) => (
            <li key={text.id}>
              <Card>
                <h2>{text.title}</h2>
                <Link className="ol-button ol-button--primary" href={`/enfant/lire/${text.slug}`}>
                  {t('read.open')}
                </Link>
              </Card>
            </li>
          ))}
        </ul>
      )}

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
      </nav>
    </Shell>
  );
}
