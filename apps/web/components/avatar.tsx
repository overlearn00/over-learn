/**
 * L'AVATAR, dessiné avec les tokens de la charte.
 *
 * Aucun fichier image, aucun visage généré. Des formes rondes et des contours
 * doux — la direction donnée par la charte v2 — et des couleurs qui viennent
 * toutes des variables du thème.
 *
 * TROIS DÉCISIONS QUI TIENNENT LE RESTE :
 *
 *  1. HUIT TEINTS, NUMÉROTÉS. La charte donne un dégradé continu de huit
 *     nuances, nommées 1 à 8 et jamais par une référence ethnique. Le teint est
 *     un axe INDÉPENDANT de la coiffure et de la tenue : aucune combinaison
 *     n'est interdite, et aucune n'est suggérée.
 *
 *  2. VOLONTAIREMENT SANS VISAGE. Un avatar d'enfant qui sourit ou fronce les
 *     sourcils raconte une émotion que le produit n'a pas à prêter à l'élève —
 *     et trois traits mal placés font vite une grimace.
 *
 *  3. LA CLÉ DE FORME EST UNE DONNÉE. `avatar_items.shape_key` vit en base :
 *     Aïda ajoute une pièce sans migration, et le jour où un illustrateur
 *     livre, les dessins se branchent sur les mêmes clés.
 *
 * Vocabulaire des clés de forme :
 *   skin        `skin-1` … `skin-8`
 *   hair        `hair-<forme>` ou `hair-<forme>-t<1..4>` (forme + nuance)
 *   outfit      `outfit-<style>`, style parmi les cinq palettes de la charte
 *   accessory   `acc-<nom>`
 *   background  `bg-<nom>`
 *
 * Une clé inconnue ne dessine rien : une pièce mal saisie laisse un trou, elle
 * ne casse pas l'écran.
 */

export interface AvatarChoice {
  skin?: string | undefined;
  hair?: string | undefined;
  outfit?: string | undefined;
  accessory?: string | undefined;
  background?: string | undefined;
}

/** Les cinq palettes vestimentaires de la charte. */
const OUTFIT_STYLES = ['streetwear', 'gothique', 'classique', 'boheme', 'sportif'] as const;
type OutfitStyle = (typeof OUTFIT_STYLES)[number];

const HAIR_SHAPES = ['court', 'long', 'boucle', 'tresses', 'foulard'] as const;
type HairShape = (typeof HAIR_SHAPES)[number];

/**
 * Teint : `skin-3` -> var(--color-avatar-skin-3). Hors liste -> rien.
 *
 * L'expression borne le numéro à 1-8 : c'est la plage des huit nuances de la
 * charte, et une clé `skin-12` ne doit pas produire une variable CSS
 * inexistante — qui se verrait comme une tête transparente.
 */
function skinColor(shape: string | undefined): string | null {
  const match = /^skin-([1-8])$/.exec(shape ?? '');
  if (!match) return null;
  return `var(--color-avatar-skin-${match[1]})`;
}

/** Coiffure : forme + nuance. `hair-long` vaut `hair-long-t1`. */
function hairOf(shape: string | undefined): { form: HairShape; color: string } | null {
  const match = /^hair-([a-z]+)(?:-t([1-4]))?$/.exec(shape ?? '');
  if (!match) return null;
  const form = match[1] as HairShape;
  if (!HAIR_SHAPES.includes(form)) return null;
  return { form, color: `var(--color-avatar-hair-${match[2] ?? '1'})` };
}

/** Tenue : la palette de son style, trois couleurs. */
function outfitOf(shape: string | undefined): { style: OutfitStyle; palette: string[] } | null {
  const match = /^outfit-([a-z]+)$/.exec(shape ?? '');
  if (!match) return null;
  const style = match[1] as OutfitStyle;
  if (!OUTFIT_STYLES.includes(style)) return null;
  return {
    style,
    palette: [1, 2, 3].map((n) => `var(--color-avatar-outfit-${style}-${n})`),
  };
}

const OUTLINE = 'var(--color-avatar-outline)';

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

  // Teint 1 par défaut : il faut bien un visage, et le défaut doit être un
  // choix explicite plutôt qu'un hasard d'ordre de table.
  const skin = skinColor(shapeOf(choice.skin)) ?? skinColor('skin-1')!;
  const hair = hairOf(shapeOf(choice.hair));
  const outfit = outfitOf(shapeOf(choice.outfit));
  const accessory = shapeOf(choice.accessory);
  const background = shapeOf(choice.background);

  // La taille vient des tokens, par la classe : aucune dimension en pixels ici.
  const className = `ol-avatar ol-avatar--${size === 'small' ? 'small' : 'large'}`;

  return (
    <svg
      aria-hidden="true"
      className={className}
      viewBox="0 0 120 120"
      xmlns="http://www.w3.org/2000/svg"
    >
      {/* --- fond ---------------------------------------------------- */}
      {background === 'bg-uni' ? (
        <circle cx="60" cy="60" style={{ fill: 'var(--color-avatar-bg)' }} r="60" />
      ) : null}
      {background === 'bg-cercles' ? (
        <>
          <circle cx="60" cy="60" style={{ fill: 'var(--color-avatar-bg)' }} r="60" />
          <circle
            cx="28"
            cy="30"
            style={{ fill: 'var(--color-surface-card)' }}
            r="11"
            opacity="0.7"
          />
          <circle
            cx="94"
            cy="86"
            style={{ fill: 'var(--color-surface-card)' }}
            r="14"
            opacity="0.7"
          />
        </>
      ) : null}

      {/* --- buste, habillé par la palette du style -------------------
          Un seul tracé pour le corps, des variations par-dessus : c'est ce qui
          garde la même construction visuelle d'un style à l'autre, comme le
          demande la charte. */}
      {outfit ? (
        <g strokeLinecap="round" strokeLinejoin="round">
          {outfit.style === 'boheme' ? (
            // Cape : elle passe DERRIÈRE le buste.
            <path d="M16 116 Q60 72 104 116 Z" style={{ fill: outfit.palette[1] }} />
          ) : null}
          <path
            d="M26 116 Q26 82 60 82 Q94 82 94 116 Z"
            style={{ fill: outfit.palette[0], stroke: OUTLINE }}
            strokeWidth="2"
          />
          {/* Col, en seconde couleur : il sépare la tête du buste sans trait noir. */}
          <path
            d="M46 84 Q60 94 74 84"
            fill="none"
            style={{ stroke: outfit.palette[1] }}
            strokeWidth="5"
          />
          {outfit.style === 'streetwear' ? (
            // Capuche, en couleur d'accent.
            <path d="M34 92 Q60 74 86 92 Q60 84 34 92 Z" style={{ fill: outfit.palette[2] }} />
          ) : null}
          {outfit.style === 'gothique' ? (
            <>
              <circle cx="60" cy="100" style={{ fill: outfit.palette[2] }} r="5" />
              <path d="M60 105 L60 112" style={{ stroke: outfit.palette[2] }} strokeWidth="3" />
            </>
          ) : null}
          {outfit.style === 'classique' ? (
            // Chemise et nœud : la troisième couleur, dosée.
            <>
              <path d="M54 86 L60 116 L66 86 Z" style={{ fill: outfit.palette[1] }} />
              <circle cx="60" cy="94" style={{ fill: outfit.palette[2] }} r="5" />
            </>
          ) : null}
          {outfit.style === 'sportif' ? (
            <>
              <path d="M30 104 L90 104" style={{ stroke: outfit.palette[1] }} strokeWidth="6" />
              <circle cx="60" cy="112" style={{ fill: outfit.palette[2] }} r="5" />
            </>
          ) : null}
        </g>
      ) : null}

      {/* --- cou et tête -------------------------------------------- */}
      <path d="M52 74 L68 74 L68 86 L52 86 Z" style={{ fill: skin }} />
      <circle cx="60" cy="50" r="28" strokeWidth="2" style={{ fill: skin, stroke: OUTLINE }} />
      {/* Oreilles : deux cercles, assez pour que la silhouette soit une tête. */}
      <circle cx="32" cy="52" r="6" strokeWidth="2" style={{ fill: skin, stroke: OUTLINE }} />
      <circle cx="88" cy="52" r="6" strokeWidth="2" style={{ fill: skin, stroke: OUTLINE }} />

      {/* --- coiffure ou couvre-chef -------------------------------- */}
      {hair ? (
        <g strokeWidth="2" strokeLinejoin="round" style={{ fill: hair.color, stroke: OUTLINE }}>
          {hair.form === 'court' ? <path d="M32 46 A28 28 0 0 1 88 46 Q60 34 32 46 Z" /> : null}
          {hair.form === 'long' ? (
            <>
              <path d="M32 46 A28 28 0 0 1 88 46 Q60 32 32 46 Z" />
              <path d="M30 46 Q24 72 32 84 Q40 74 38 50 Z" />
              <path d="M90 46 Q96 72 88 84 Q80 74 82 50 Z" />
            </>
          ) : null}
          {hair.form === 'boucle' ? (
            <>
              <circle cx="40" cy="32" r="13" />
              <circle cx="60" cy="25" r="14" />
              <circle cx="80" cy="32" r="13" />
              <circle cx="33" cy="46" r="10" />
              <circle cx="87" cy="46" r="10" />
            </>
          ) : null}
          {hair.form === 'tresses' ? (
            <>
              <path d="M32 46 A28 28 0 0 1 88 46 Q60 32 32 46 Z" />
              <path d="M28 50 Q22 76 28 90 Q36 78 36 52 Z" />
              <path d="M92 50 Q98 76 92 90 Q84 78 84 52 Z" />
              <circle cx="30" cy="94" style={{ fill: 'var(--color-brand-accent)' }} r="5" />
              <circle cx="90" cy="94" style={{ fill: 'var(--color-brand-accent)' }} r="5" />
            </>
          ) : null}
          {hair.form === 'foulard' ? (
            <>
              <path d="M30 52 A30 30 0 0 1 90 52 Q60 36 30 52 Z" />
              <path d="M88 50 Q104 58 98 70 Q86 64 84 56 Z" />
            </>
          ) : null}
        </g>
      ) : null}

      {/* --- accessoires -------------------------------------------- */}
      {accessory === 'acc-lunettes' ? (
        <g fill="none" style={{ stroke: 'var(--color-text-primary)' }} strokeWidth="3">
          <circle cx="48" cy="54" r="11" />
          <circle cx="72" cy="54" r="11" />
          <path d="M59 54 L61 54" />
        </g>
      ) : null}
      {accessory === 'acc-casquette' ? (
        <g style={{ stroke: OUTLINE }} strokeWidth="2" strokeLinejoin="round">
          <path d="M31 42 A29 29 0 0 1 89 42 Z" style={{ fill: 'var(--color-brand-accent)' }} />
          <path d="M60 40 L104 40 Q104 48 60 48 Z" style={{ fill: 'var(--color-brand-accent)' }} />
        </g>
      ) : null}
      {accessory === 'acc-etoile' ? (
        <path
          d="M94 20 L97 28 L105 28 L99 33 L101 41 L94 36 L87 41 L89 33 L83 28 L91 28 Z"
          strokeWidth="2"
          style={{ fill: 'var(--color-surface-celebrate)', stroke: OUTLINE }}
        />
      ) : null}
      {/* Médaille : la série de sept jours. Or, parce que c'est un moment de
          réussite — le seul usage que la charte autorise pour cette couleur. */}
      {accessory === 'acc-medaille' ? (
        <g>
          <path
            d="M52 86 L60 100 L68 86"
            fill="none"
            style={{ stroke: 'var(--color-brand-accent)' }}
            strokeWidth="4"
          />
          <circle
            cx="60"
            cy="106"
            r="9"
            strokeWidth="2"
            style={{ fill: 'var(--color-surface-celebrate)', stroke: OUTLINE }}
          />
          <circle
            cx="60"
            cy="106"
            fill="none"
            r="4"
            style={{ stroke: 'var(--color-text-on-celebrate)' }}
            strokeWidth="2"
          />
        </g>
      ) : null}
    </svg>
  );
}
