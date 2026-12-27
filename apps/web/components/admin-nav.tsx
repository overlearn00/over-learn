import type { Translator } from '@over-learn/i18n';
import { changeStatusAction, deleteContentAction } from '@/app/admin/actions';
import { ConfirmAction, Submit } from '@/components/ui';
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
export function PublishState({
  blocker,
  t,
  id,
}: {
  blocker: string | null;
  t: Translator;
  /**
   * Identifiant du motif, pour que le bouton « Publier » grisé puisse le
   * désigner. Sans lui, un lecteur d'écran annonce « Publier, indisponible »
   * et s'arrête là : la raison est à l'écran, mais pas sur le bouton.
   */
  id?: string;
}) {
  if (!blocker) return <p className="ol-hint">{t('admin.publishable')}</p>;
  return (
    <p className="ol-alert ol-alert--info" id={id}>
      {t('admin.blocked', { reason: blocker })}
    </p>
  );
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
  blocker = null,
  reasonId,
}: {
  entity: 'exercise' | 'text' | 'lesson' | 'theme' | 'badge' | 'avatar_item' | 'media' | 'faq_item';
  id: string;
  status: ContentStatus;
  next: string;
  transitions: ContentStatus[];
  t: Translator;
  /**
   * Le motif qui empêche de publier, quand l'écran l'a déjà demandé à la base.
   *
   * La recette du 11 novembre 2026 a relevé le geste inutile : « Publier »
   * s'offrait sur un exercice incomplet, le clic partait, et la base répondait
   * OL031. L'information existait pourtant AVANT le clic — elle était affichée
   * trois lignes plus haut. Le bouton la porte désormais.
   *
   * Le bouton grisé n'est PAS la règle : `content_publish_check` reste la
   * garde, et un formulaire forgé se heurte toujours à elle.
   */
  blocker?: string | null;
  /**
   * Identifiant d'un motif DÉJÀ affiché à côté (celui de `PublishState`).
   * Quand il est donné, ce composant ne réécrit pas la phrase : il la désigne.
   */
  reasonId?: string;
}) {
  const ownReasonId = `${entity}-${id}-blocked`;
  const describedBy = reasonId ?? ownReasonId;

  return (
    <div className="ol-row">
      {transitions.map((target) => {
        const blocked = target === 'published' && blocker !== null;
        return (
          <form action={changeStatusAction} key={target}>
            <input name="entity" type="hidden" value={entity} />
            <input name="id" type="hidden" value={id} />
            <input name="status" type="hidden" value={target} />
            <input name="next" type="hidden" value={next} />
            <Submit
              label={t(actionKey(status, target))}
              {...(target === 'archived' ? { variant: 'danger' as const } : {})}
              {...(blocked ? { disabled: true, describedBy } : {})}
            />
          </form>
        );
      })}
      {blocker !== null && !reasonId ? (
        <span className="ol-hint" id={ownReasonId}>
          {t('admin.blocked', { reason: blocker })}
        </span>
      ) : null}
    </div>
  );
}

/**
 * SUPPRIMER, quand la base le permet.
 *
 * Elle ne le permet que pour ce qui n'a servi à personne : un brouillon jamais
 * publié, jamais répondu — ou une formule sans tarif Stripe. Partout ailleurs,
 * le bouton est inerte et porte le motif, comme « Publier » (recette du
 * 11 novembre 2026, n° 17 et n° 18). Permise, elle se confirme : rien ne se récupère.
 *
 * Le bouton grisé n'est PAS la règle : `delete_content` relit la même fonction
 * et refuse avec OL065 un formulaire forgé.
 */
export function DeleteAction({
  entity,
  id,
  next,
  target,
  blocker,
  t,
  reasonId = `${entity}-${id}-undeletable`,
}: {
  entity: 'exercise' | 'text' | 'lesson' | 'faq_item' | 'plan';
  id: string;
  /** Où retourner : la LISTE, puisque la fiche n'existera plus. */
  next: string;
  /** Le titre de ce qui part, tel que la liste le montre. */
  target: string;
  blocker: string | null;
  t: Translator;
  /** À donner quand le même élément a deux boutons sur la page. */
  reasonId?: string;
}) {
  const label = t('admin.action.delete');

  if (blocker !== null) {
    return (
      <div className="ol-row">
        <Submit describedBy={reasonId} disabled label={label} variant="danger" />
        <span className="ol-hint" id={reasonId}>
          {t('admin.delete.blocked', { reason: blocker })}
        </span>
      </div>
    );
  }

  return (
    <ConfirmAction label={label} target={target}>
      <form action={deleteContentAction}>
        <input name="entity" type="hidden" value={entity} />
        <input name="id" type="hidden" value={id} />
        <input name="next" type="hidden" value={next} />
        <Submit label={label} variant="danger" />
      </form>
    </ConfirmAction>
  );
}
