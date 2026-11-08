import type { Translator } from '@over-learn/i18n';

/**
 * BARRE D'AVANCEMENT DE LECTURE.
 *
 * `div` et non `progress` : le rendu de `progress` n'est pas stylable de la
 * même façon d'un navigateur à l'autre, et la maquette demande une barre fine
 * aux extrémités arrondies. Ce qui compte pour un lecteur d'écran — le rôle et
 * les trois valeurs — est porté par les attributs ARIA, et le texte sous la
 * barre dit la même chose en mots : jamais une information par la seule forme.
 */
export function ProgressBar({
  t,
  read,
  total,
  completed,
}: {
  t: Translator;
  read: number;
  total: number;
  completed: boolean;
}) {
  const safeTotal = Math.max(total, 1);
  const ratio = Math.min(Math.max(read / safeTotal, 0), 1);
  const label = completed
    ? t('courses.completed')
    : read === 0
      ? t('courses.progress.none')
      : read === 1
        ? t('courses.progress.one', { total: safeTotal })
        : t('courses.progress', { read, total: safeTotal });

  return (
    <>
      <div
        aria-valuemax={safeTotal}
        aria-valuemin={0}
        aria-valuenow={read}
        aria-valuetext={label}
        className="ol-progress"
        role="progressbar"
      >
        {/* La largeur est la SEULE valeur calculée à l'affichage : un
            pourcentage n'est pas un style en dur, c'est la donnée elle-même. */}
        <div className="ol-progress__fill" style={{ inlineSize: `${ratio * 100}%` }} />
      </div>
      <span className="ol-card-meta">{label}</span>
    </>
  );
}
