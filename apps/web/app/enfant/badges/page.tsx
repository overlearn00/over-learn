import Link from 'next/link';
import { redirect } from 'next/navigation';
import { Shell } from '@/components/shell';
import { Card } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { getActiveChild, isParentUnlocked, requireOnboardedParent } from '@/lib/session';
import { DEFAULT_LOCALE } from '@over-learn/i18n';

/**
 * LA GALERIE DE BADGES.
 *
 * Gagnés ET à gagner, dans la même liste, avec la condition écrite en clair.
 * Un badge dont on ignore la règle n'est pas un objectif, c'est une surprise —
 * et une surprise ne fait travailler personne.
 */
export const dynamic = 'force-dynamic';

export default async function BadgesPage() {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect('/enfant/entrer');

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const { data: badges } = await client
    .from('badges')
    .select('code, label, description')
    .order('sort_order');

  const { data: earned } = await client
    .from('student_badges')
    .select('badge_code, awarded_at')
    .eq('child_id', child.id);

  const earnedCodes = new Set((earned ?? []).map((row) => row.badge_code));
  const text = (value: unknown): string => {
    const byLang = value as Record<string, string> | null;
    return byLang?.[locale] ?? byLang?.[DEFAULT_LOCALE] ?? '';
  };

  return (
    <Shell childMode client={client} locale={locale} signedIn t={t}>
      <h1>{t('badges.title')}</h1>

      {(badges ?? []).length === 0 ? (
        <Card>
          <p className="ol-muted">{t('badges.empty')}</p>
        </Card>
      ) : (
        <ul className="ol-list">
          {(badges ?? []).map((badge) => (
            <li key={badge.code}>
              <Card>
                <h2>{text(badge.label)}</h2>
                <p className="ol-muted">
                  {earnedCodes.has(badge.code) ? t('badges.earned') : t('badges.to.earn')}
                </p>
                <p className="ol-prose">{text(badge.description)}</p>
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
