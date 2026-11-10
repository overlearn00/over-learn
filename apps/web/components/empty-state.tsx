import type { ReactNode } from 'react';

/**
 * ÉTAT VIDE ILLUSTRÉ — l'espace parent avant les premiers pas.
 *
 * Un écran vide qui dit seulement « rien ici » laisse le parent se demander
 * s'il a fait une erreur. Celui-ci dit ce qui manque et ce qu'il faut faire, et
 * l'illustration dit, avant même de lire, que c'est normal.
 *
 * L'ILLUSTRATION EST ORIGINALE et dessinée ici : un livre ouvert, une étoile,
 * deux bulles — les objets du produit, sans personnage ni marque tierce, comme
 * l'exige le plan de la design v2. Formes rondes, contours doux, couleurs des
 * tokens de la charte : elle change de mode avec le reste de l'écran. Elle est
 * décorative (`aria-hidden`) : le texte à côté porte tout le sens.
 *
 * Trois variantes, une par situation : aucun enfant, aucun message, aucune
 * activité. Le dessin change, la structure non.
 */
export type EmptyKind = 'children' | 'messages' | 'activity';

function Illustration({ kind }: { kind: EmptyKind }) {
  return (
    <svg aria-hidden="true" className="ol-empty__art" viewBox="0 0 160 120">
      {/* Le sol : une ellipse crème, commune aux trois dessins. */}
      <ellipse cx="80" cy="104" rx="62" ry="10" style={{ fill: 'var(--ol-panel-bg)' }} />

      {kind === 'children' ? (
        <>
          {/* Deux silhouettes rondes, sans visage : la place d'un enfant. */}
          <circle cx="62" cy="48" r="16" style={{ fill: 'var(--color-avatar-skin-3)' }} />
          <path
            d="M38 102 Q38 70 62 70 Q86 70 86 102 Z"
            style={{ fill: 'var(--color-brand-primary)' }}
          />
          <circle cx="104" cy="58" r="12" style={{ fill: 'var(--color-avatar-skin-6)' }} />
          <path
            d="M86 102 Q86 78 104 78 Q122 78 122 102 Z"
            style={{ fill: 'var(--color-surface-celebrate)' }}
          />
          <path
            d="M118 26 L120 32 L126 32 L121 36 L123 42 L118 38 L113 42 L115 36 L110 32 L116 32 Z"
            style={{ fill: 'var(--color-surface-celebrate)' }}
          />
        </>
      ) : null}

      {kind === 'messages' ? (
        <>
          {/* Deux bulles de dialogue, la seconde en attente. */}
          <rect
            height="34"
            rx="12"
            style={{ fill: 'var(--color-brand-primary)' }}
            width="70"
            x="30"
            y="30"
          />
          <path d="M44 64 L44 76 L56 64 Z" style={{ fill: 'var(--color-brand-primary)' }} />
          <rect
            height="28"
            rx="12"
            style={{ fill: 'var(--ol-panel-bg)', stroke: 'var(--color-border-default)' }}
            strokeWidth="2"
            width="56"
            x="76"
            y="62"
          />
          <circle cx="92" cy="76" r="3" style={{ fill: 'var(--color-text-muted)' }} />
          <circle cx="104" cy="76" r="3" style={{ fill: 'var(--color-text-muted)' }} />
          <circle cx="116" cy="76" r="3" style={{ fill: 'var(--color-text-muted)' }} />
        </>
      ) : null}

      {kind === 'activity' ? (
        <>
          {/* Un livre ouvert, et une étoile qui attend d'être gagnée. */}
          <path
            d="M80 46 Q60 36 36 40 L36 92 Q60 88 80 98 Z"
            style={{ fill: 'var(--color-surface-card)', stroke: 'var(--color-border-strong)' }}
            strokeWidth="2"
          />
          <path
            d="M80 46 Q100 36 124 40 L124 92 Q100 88 80 98 Z"
            style={{ fill: 'var(--color-surface-card)', stroke: 'var(--color-border-strong)' }}
            strokeWidth="2"
          />
          <path
            d="M80 14 L84 24 L95 24 L86 30 L89 40 L80 34 L71 40 L74 30 L65 24 L76 24 Z"
            style={{ fill: 'var(--color-surface-celebrate)' }}
          />
        </>
      ) : null}
    </svg>
  );
}

export function EmptyState({
  kind,
  title,
  body,
  action,
}: {
  kind: EmptyKind;
  title: string;
  body: string;
  /** L'action qui sort de l'état vide, s'il y en a une. */
  action?: ReactNode;
}) {
  return (
    <section className="ol-empty">
      <Illustration kind={kind} />
      <div className="ol-empty__text">
        <h2 className="ol-card-title">{title}</h2>
        <p className="ol-prose">{body}</p>
        {action}
      </div>
    </section>
  );
}
