import Link from 'next/link';
import { redirect } from 'next/navigation';
import { saveAvatarAction } from '@/app/enfant/avatar/actions';
import { Avatar, type AvatarChoice } from '@/components/avatar';
import { ChildShell } from '@/components/child-shell';
import { Card, FormStatus, Submit } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import {
  childEntryPath,
  getActiveChild,
  isParentUnlocked,
  requireOnboardedParent,
} from '@/lib/session';
import { DEFAULT_LOCALE } from '@over-learn/i18n';

/**
 * CONSTRUIRE SON AVATAR.
 *
 * Les pièces verrouillées sont affichées, désactivées, avec le badge qui les
 * ouvre. Les cacher ferait disparaître l'objectif : un enfant ne travaille pas
 * pour quelque chose qu'il ignore.
 */
export const dynamic = 'force-dynamic';

const CATEGORIES = ['skin', 'hair', 'outfit', 'accessory', 'background'] as const;

/**
 * Teint et fond portent toujours une valeur : un avatar sans teint n'est pas
 * un choix de style, c'est un trou. Les autres catégories peuvent rester
 * vides — ne pas porter de chapeau est une décision.
 */
const ALWAYS_SET = new Set<string>(['skin', 'background']);

export default async function AvatarPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await isParentUnlocked(userId)) redirect(childEntryPath('/enfant/avatar'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const { e, ok } = await searchParams;

  const { data: items } = await client
    .from('avatar_items')
    .select('key, category, label, shape_key, unlock_badge_code')
    .order('sort_order');

  const { data: earned } = await client
    .from('student_badges')
    .select('badge_code')
    .eq('child_id', child.id);

  const { data: badges } = await client.from('badges').select('code, label');

  const { data: childRow } = await client
    .from('children')
    .select('avatar')
    .eq('id', child.id)
    .maybeSingle();

  const current = (childRow?.avatar ?? {}) as AvatarChoice;
  const earnedCodes = new Set((earned ?? []).map((row) => row.badge_code));
  const badgeLabel = new Map(
    (badges ?? []).map((row) => {
      const label = row.label as Record<string, string> | null;
      return [row.code, label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? row.code];
    }),
  );

  const shapes = Object.fromEntries((items ?? []).map((item) => [item.key, item.shape_key]));

  // Valeur par défaut des catégories obligatoires : la première pièce de la
  // catégorie, dans l'ordre d'affichage.
  const defaults: AvatarChoice = {};
  for (const category of CATEGORIES) {
    if (!ALWAYS_SET.has(category)) continue;
    const first = (items ?? []).find((item) => item.category === category);
    if (first) defaults[category] = first.key;
  }

  return (
    <ChildShell t={t} tab="home">
      <h1 className="ol-screen-title">{t('avatar.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <Card>
        {/* L'aperçu montre ce que le formulaire propose, défauts compris : un
            aperçu sans teint alors que « Teint clair » est coché ressemblerait
            à une panne. */}
        <Avatar choice={{ ...defaults, ...current }} shapes={shapes} />
      </Card>

      <form action={saveAvatarAction} className="ol-stack">
        {CATEGORIES.map((category) => {
          const ofCategory = (items ?? []).filter((item) => item.category === category);
          if (ofCategory.length === 0) return null;

          return (
            <fieldset className="ol-stack ol-stack--tight" key={category}>
              <legend>{t(`avatar.category.${category}`)}</legend>

              {ALWAYS_SET.has(category) ? null : (
                <label className="ol-choice" htmlFor={`${category}-none`}>
                  <input
                    defaultChecked={!current[category]}
                    id={`${category}-none`}
                    name={category}
                    type="radio"
                    value=""
                  />
                  <span className="ol-choice-text">{t('avatar.none')}</span>
                </label>
              )}

              {ofCategory.map((item, position) => {
                const label = item.label as Record<string, string> | null;
                const unlocked = !item.unlock_badge_code || earnedCodes.has(item.unlock_badge_code);
                // Rien de choisi dans une catégorie obligatoire : la première
                // pièce fait office de valeur par défaut.
                const checked =
                  current[category] === item.key ||
                  (ALWAYS_SET.has(category) && !current[category] && position === 0);

                return (
                  <label className="ol-choice" htmlFor={`item-${item.key}`} key={item.key}>
                    <input
                      defaultChecked={checked}
                      disabled={!unlocked}
                      id={`item-${item.key}`}
                      name={category}
                      type="radio"
                      value={item.key}
                    />
                    <span className="ol-choice-text">
                      <span>{label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? item.key}</span>
                      {unlocked ? null : (
                        <span className="ol-muted">
                          {t('avatar.locked', {
                            badge: badgeLabel.get(item.unlock_badge_code ?? '') ?? '',
                          })}
                        </span>
                      )}
                    </span>
                  </label>
                );
              })}
            </fieldset>
          );
        })}

        <Submit label={t('common.save')} variant="primary" />
      </form>

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
      </nav>
    </ChildShell>
  );
}
