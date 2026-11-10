import Link from 'next/link';
import { redirect } from 'next/navigation';
import { saveAvatarAction } from '@/app/enfant/avatar/actions';
import { AvatarEditor, type AvatarItem } from '@/components/avatar-editor';
import type { AvatarChoice } from '@/components/avatar';
import { ChildShell } from '@/components/child-shell';
import { FormStatus } from '@/components/ui';
import { getPage } from '@/lib/i18n';
import { listChildBadges } from '@/lib/resources';
import {
  childEntryPath,
  getActiveChild,
  mustEnterChildMode,
  requireOnboardedParent,
} from '@/lib/session';
import { DEFAULT_LOCALE } from '@over-learn/i18n';

/**
 * CONSTRUIRE SON AVATAR — la page qui réunit les données.
 *
 * Tout ce qui est lu l'est ici, côté serveur et sous la RLS : les pièces, les
 * badges gagnés, le choix en cours. L'éditeur lui-même est un composant client,
 * parce que l'aperçu doit suivre la sélection sans aller-retour — mais il ne
 * lit rien et ne décide rien.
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
const ALWAYS_SET = ['skin', 'background'] as const;

export default async function AvatarPage({
  searchParams,
}: {
  searchParams: Promise<{ e?: string; ok?: string }>;
}) {
  const { client, userId, state } = await requireOnboardedParent();
  const { locale, t } = await getPage(client, state.locale);

  if (await mustEnterChildMode(userId)) redirect(childEntryPath('/enfant/avatar'));

  const child = await getActiveChild(client, userId, locale);
  if (!child) redirect('/qui-joue');

  const { e, ok } = await searchParams;

  const [{ data: items }, badges, { data: childRow }] = await Promise.all([
    client
      .from('avatar_items')
      .select('key, category, label, shape_key, unlock_badge_code')
      .order('sort_order'),
    listChildBadges(client, locale, child.id),
    client.from('children').select('avatar').eq('id', child.id).maybeSingle(),
  ]);

  const current = (childRow?.avatar ?? {}) as AvatarChoice;
  const earnedCodes = new Set(badges.filter((badge) => badge.earned).map((badge) => badge.code));
  const badgeLabel = new Map(badges.map((badge) => [badge.code, badge.label]));

  const shapes = Object.fromEntries((items ?? []).map((item) => [item.key, item.shape_key]));

  const pieces: AvatarItem[] = (items ?? []).map((item) => {
    const label = item.label as Record<string, string> | null;
    const unlocked = !item.unlock_badge_code || earnedCodes.has(item.unlock_badge_code);
    return {
      key: item.key,
      category: item.category,
      label: label?.[locale] ?? label?.[DEFAULT_LOCALE] ?? item.key,
      shapeKey: item.shape_key,
      lockedLabel: unlocked
        ? null
        : t('avatar.locked.short', { badge: badgeLabel.get(item.unlock_badge_code ?? '') ?? '' }),
    };
  });

  // Valeur par défaut des catégories obligatoires : la première pièce de la
  // catégorie, dans l'ordre d'affichage.
  const defaults: AvatarChoice = {};
  for (const category of ALWAYS_SET) {
    const first = pieces.find((item) => item.category === category);
    if (first) defaults[category] = first.key;
  }

  return (
    <ChildShell t={t} tab="home" wide>
      <h1 className="ol-screen-title">{t('avatar.title')}</h1>

      <FormStatus errorKey={e} successKey={ok} t={t} />

      <AvatarEditor
        action={saveAvatarAction}
        alwaysSet={ALWAYS_SET}
        categories={CATEGORIES}
        current={current}
        defaults={defaults}
        items={pieces}
        labels={{
          categories: Object.fromEntries(
            CATEGORIES.map((category) => [category, t(`avatar.category.${category}`)]),
          ),
          none: t('avatar.none'),
          preview: t('avatar.preview'),
          save: t('common.save'),
        }}
        shapes={shapes}
      />

      <nav className="ol-row">
        <Link className="ol-button" href="/enfant">
          {t('common.back')}
        </Link>
      </nav>
    </ChildShell>
  );
}
