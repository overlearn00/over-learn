import type { Translator } from '@over-learn/i18n';
import { changeStatusAction } from '@/app/admin/actions';
import { Submit } from '@/components/ui';
import type { ContentStatus } from '@/lib/admin';

/**
 * Les petites briques qui reviennent sur chaque écran d'administration :
 * l'étiquette de statut, le motif de non-publication, les boutons de
 * transition.
 *
 * La NAVIGATION, elle, a quitté ce fichier au design v2 : elle est devenue une
 * coquille (`components/admin-shell.tsx`), parce qu'une colonne latérale n'est
 * pas une brique qu'on pose au milieu du contenu — c'est une enveloppe.
 *
 * Rendues côté serveur comme tout le reste. Aucun texte écrit ici : le statut
 * `draft` s'affiche par la clé `admin.status.draft`, donc il se traduit et se
 * corrige depuis la base.
 */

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
  entity: 'exercise' | 'text' | 'lesson' | 'theme' | 'badge' | 'avatar_item' | 'media' | 'faq_item';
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
