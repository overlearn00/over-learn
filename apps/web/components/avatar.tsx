/**
 * L'AVATAR, dessiné avec les tokens.
 *
 * Aucun fichier image, aucun visage généré. Des formes géométriques, et des
 * couleurs qui viennent toutes des variables du thème : la charte n'existe pas
 * encore, et inventer un style ici coûterait son remplacement complet.
 *
 * Volontairement sans yeux ni bouche. Un avatar d'enfant qui sourit ou qui
 * fronce les sourcils raconte une émotion que le produit n'a pas à prêter à
 * l'élève — et trois traits mal placés font vite une grimace.
 *
 * Le jour où un illustrateur livre, les dessins se branchent sur les mêmes
 * clés de forme : un changement de données, pas de code.
 */

export interface AvatarChoice {
  skin?: string | undefined;
  hair?: string | undefined;
  outfit?: string | undefined;
  accessory?: string | undefined;
  background?: string | undefined;
}

/** Les clés de forme connues, et leur rendu. Une clé inconnue ne dessine rien. */
const SKIN_FILL: Record<string, string> = {
  'skin-1': 'var(--color-surface-sunken)',
  'skin-2': 'var(--color-border-default)',
  'skin-3': 'var(--color-text-secondary)',
};

export function Avatar({
  choice,
  shapes,
  size = 'medium',
}: {
  choice: AvatarChoice;
  /** Clé de pièce -> clé de forme, lue en base. */
  shapes: Record<string, string>;
  size?: 'small' | 'medium';
}) {
  const shapeOf = (key: string | undefined): string | undefined => (key ? shapes[key] : undefined);

  const skin = shapeOf(choice.skin) ?? 'skin-1';
  const hair = shapeOf(choice.hair);
  const outfit = shapeOf(choice.outfit);
  const accessory = shapeOf(choice.accessory);
  const background = shapeOf(choice.background);

  const dimension = size === 'small' ? 64 : 160;

  return (
    <svg
      aria-hidden="true"
      className="ol-avatar"
      height={dimension}
      viewBox="0 0 120 120"
      width={dimension}
      xmlns="http://www.w3.org/2000/svg"
    >
      {background === 'bg-1' ? (
        <rect fill="var(--color-surface-sunken)" height="120" rx="12" width="120" />
      ) : null}
      {background === 'bg-2' ? (
        <>
          <rect fill="var(--color-surface-sunken)" height="120" rx="12" width="120" />
          <circle cx="24" cy="26" fill="var(--color-surface-card)" r="14" />
          <circle cx="96" cy="96" fill="var(--color-surface-card)" r="18" />
        </>
      ) : null}

      {/* Buste */}
      {outfit === 'outfit-1' ? (
        <rect fill="var(--color-border-strong)" height="34" rx="14" width="66" x="27" y="78" />
      ) : null}
      {outfit === 'outfit-2' ? (
        <>
          <rect fill="var(--color-border-strong)" height="34" rx="14" width="66" x="27" y="78" />
          <rect fill="var(--color-surface-card)" height="4" width="66" x="27" y="88" />
          <rect fill="var(--color-surface-card)" height="4" width="66" x="27" y="98" />
        </>
      ) : null}
      {outfit === 'outfit-3' ? (
        <>
          <path d="M18 112 L60 76 L102 112 Z" fill="var(--color-text-link)" />
          <rect fill="var(--color-border-strong)" height="34" rx="14" width="66" x="27" y="78" />
        </>
      ) : null}

      {/* Tête */}
      <circle cx="60" cy="52" fill={SKIN_FILL[skin] ?? SKIN_FILL['skin-1']} r="30" />

      {/* Cheveux */}
      {hair === 'hair-1' ? (
        <path
          d="M30 46 A30 30 0 0 1 90 46 L90 36 A30 30 0 0 0 30 36 Z"
          fill="var(--color-text-primary)"
        />
      ) : null}
      {hair === 'hair-2' ? (
        <>
          <path
            d="M30 46 A30 30 0 0 1 90 46 L90 34 A30 30 0 0 0 30 34 Z"
            fill="var(--color-text-primary)"
          />
          <rect fill="var(--color-text-primary)" height="38" rx="7" width="14" x="24" y="44" />
          <rect fill="var(--color-text-primary)" height="38" rx="7" width="14" x="82" y="44" />
        </>
      ) : null}
      {hair === 'hair-3' ? (
        <>
          <circle cx="40" cy="32" fill="var(--color-text-primary)" r="13" />
          <circle cx="60" cy="26" fill="var(--color-text-primary)" r="14" />
          <circle cx="80" cy="32" fill="var(--color-text-primary)" r="13" />
        </>
      ) : null}
      {hair === 'hair-4' ? (
        <>
          <path
            d="M30 46 A30 30 0 0 1 90 46 L90 34 A30 30 0 0 0 30 34 Z"
            fill="var(--color-text-primary)"
          />
          <rect fill="var(--color-text-primary)" height="46" rx="5" width="10" x="26" y="46" />
          <rect fill="var(--color-text-primary)" height="46" rx="5" width="10" x="84" y="46" />
          <circle cx="31" cy="94" fill="var(--color-text-link)" r="5" />
          <circle cx="89" cy="94" fill="var(--color-text-link)" r="5" />
        </>
      ) : null}

      {/* Accessoires */}
      {accessory === 'acc-1' ? (
        <>
          <circle
            cx="48"
            cy="54"
            fill="none"
            r="11"
            stroke="var(--color-text-primary)"
            strokeWidth="3"
          />
          <circle
            cx="74"
            cy="54"
            fill="none"
            r="11"
            stroke="var(--color-text-primary)"
            strokeWidth="3"
          />
          <line
            stroke="var(--color-text-primary)"
            strokeWidth="3"
            x1="59"
            x2="63"
            y1="54"
            y2="54"
          />
        </>
      ) : null}
      {accessory === 'acc-2' ? (
        <>
          <path d="M30 40 A30 30 0 0 1 90 40 Z" fill="var(--color-text-link)" />
          <rect fill="var(--color-text-link)" height="7" rx="3" width="46" x="56" y="38" />
        </>
      ) : null}
      {accessory === 'acc-3' ? (
        <path
          d="M92 22 L95 30 L103 30 L97 35 L99 43 L92 38 L85 43 L87 35 L81 30 L89 30 Z"
          fill="var(--color-feedback-warning-fg)"
        />
      ) : null}
      {/* Médaille : la série de sept jours. Un ruban et un disque, dessinés
          avec les mêmes tokens que le reste — aucune couleur en dur ici. */}
      {accessory === 'acc-4' ? (
        <>
          <path
            d="M52 88 L60 100 L68 88"
            fill="none"
            stroke="var(--color-text-link)"
            strokeWidth="4"
          />
          <circle cx="60" cy="107" fill="var(--color-feedback-warning-fg)" r="8" />
          <circle
            cx="60"
            cy="107"
            fill="none"
            r="4"
            stroke="var(--color-surface-page)"
            strokeWidth="2"
          />
        </>
      ) : null}
    </svg>
  );
}
