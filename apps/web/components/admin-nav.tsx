import Link from 'next/link';
import type { Translator } from '@over-learn/i18n';
import { changeStatusAction } from '@/app/admin/actions';
import { Submit } from '@/components/ui';
import type { ContentStatus } from '@/lib/admin';

/**
 * Navigation de l'administration, et les deux petites briques qui reviennent
 * sur chaque écran : l'étiquette de statut et le motif de non-publication.
 *
 * Rendues côté serveur comme tout le reste. Aucun texte écrit ici : le statut
 * `draft` s'affiche par la clé `admin.status.draft`, donc il se traduit et se
 * corrige depuis la base.
 */

export function AdminNav({ t }: { t: Translator }) {
  return (
    <nav className="ol-row">
      <Link href="/admin">{t('admin.nav.home')}</Link>
      <Link href="/admin/exercices">{t('admin.nav.exercises')}</Link>
      <Link href="/admin/textes">{t('admin.nav.texts')}</Link>
      <Link href="/admin/lecons">{t('admin.nav.lessons')}</Link>
      <Link href="/admin/themes">{t('admin.nav.themes')}</Link>
      <Link href="/admin/matieres">{t('admin.nav.subjects')}</Link>
      <Link href="/admin/textes-interface">{t('admin.nav.strings')}</Link>
      <Link href="/admin/badges">{t('admin.nav.badges')}</Link>
      <Link href="/admin/avatar">{t('admin.nav.avatar')}</Link>
      <Link href="/admin/reglages">{t('admin.nav.settings')}</Link>
      <Link href="/admin/mentions">{t('admin.nav.legal')}</Link>
      <Link href="/admin/equipe">{t('admin.nav.team')}</Link>
      <Link href="/admin/journal">{t('admin.nav.journal')}</Link>
      <Link href="/admin/familles">{t('admin.nav.families')}</Link>
      <Link href="/admin/medias">{t('admin.nav.media')}</Link>
      <Link href="/admin/import">{t('admin.nav.import')}</Link>
      <Link href="/admin/securite">{t('admin.nav.security')}</Link>
      <Link href="/admin/simulation">{t('admin.nav.simulation')}</Link>
    </nav>
  );
}

export function StatusTag({ status, t }: { status: ContentStatus; t: Translator }) {
  return <span className="ol-muted">{t(`admin.status.${status}`)}</span>;
}

/**
 * Le motif vient de la base, calculé par la même fonction que la garde
 * d'écriture : l'écran ne peut donc pas annoncer « prêt à publier » sur un
 * élément que l'écriture refusera.
 */
export function PublishState({ blocker, t }: { blocker: string | null; t: Translator }) {
  if (!blocker) return <p className="ol-hint">{t('admin.publishable')}</p>;
  return <p className="ol-alert ol-alert--info">{t('admin.blocked', { reason: blocker })}</p>;
}

/**
 * Les boutons de changement de statut, un formulaire par transition.
 *
 * Un formulaire par bouton plutôt qu'un menu : sans JavaScript, c'est la seule
 * façon d'envoyer une valeur différente selon le bouton cliqué, et cela reste
 * annonçable au lecteur d'écran — chaque bouton dit ce qu'il fait.
 *
 * Le libellé dépend du couple (statut actuel, statut visé) : passer de publié
 * à brouillon, c'est « dépublier » ; depuis un archivage, c'est « remettre en
 * brouillon ». Le même changement de statut n'est pas le même geste.
 */
function actionKey(from: ContentStatus, to: ContentStatus): string {
  if (to === 'review') return 'admin.action.review';
  if (to === 'published') return 'admin.action.publish';
  if (to === 'archived') return 'admin.action.archive';
  return from === 'published' ? 'admin.action.unpublish' : 'admin.action.draft';
}

export function StatusActions({
  entity,
  id,
  status,
  next,
  transitions,
  t,
}: {
  entity: 'exercise' | 'text' | 'lesson' | 'theme' | 'badge' | 'avatar_item' | 'media';
  id: string;
  status: ContentStatus;
  next: string;
  transitions: ContentStatus[];
  t: Translator;
}) {
  return (
    <div className="ol-row">
      {transitions.map((target) => (
        <form action={changeStatusAction} key={target}>
          <input name="entity" type="hidden" value={entity} />
          <input name="id" type="hidden" value={id} />
          <input name="status" type="hidden" value={target} />
          <input name="next" type="hidden" value={next} />
          <Submit
            label={t(actionKey(status, target))}
            {...(target === 'archived' ? { variant: 'danger' as const } : {})}
          />
        </form>
      ))}
    </div>
  );
}
