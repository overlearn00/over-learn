import type { Translator } from '@over-learn/i18n';
import type { SubjectTone } from '@/lib/subject-tone';

/**
 * BARRE D'AVANCEMENT.
 *
 * `div` et non `progress` : le rendu de `progress` n'est pas stylable de la
 * même façon d'un navigateur à l'autre, et la maquette demande une barre fine
 * aux extrémités arrondies. Ce qui compte pour un lecteur d'écran — le rôle et
 * les trois valeurs — est porté par les attributs ARIA, et le texte sous la
 * barre dit la même chose en mots : jamais une information par la seule forme.
 *
 * `label` permet de la réemployer hors de la lecture — une série d'exercices
 * dit « Question 2 sur 5 », pas « 2 pages lues sur 5 ». Le libellé par défaut
 * reste celui des ressources, le cas le plus fréquent. Une seconde barre aurait
 * voulu dire deux implémentations d'ARIA, donc une des deux fausse un jour.
 */
export function ProgressBar({
  t,
  read,
  total,
  completed,
  label: given,
  tone,
}: {
  t: Translator;
  read: number;
  total: number;
  completed: boolean;
  label?: string | undefined;
  /**
   * Teinte de la matière, quand la barre en concerne une. La PISTE change avec
   * elle, pas seulement le remplissage : l'or sur la piste crème passait sous
   * le seuil de contraste, et l'on ne voyait plus où en était l'enfant.
   */
  tone?: SubjectTone | undefined;
}) {
  const safeTotal = Math.max(total, 1);
  const ratio = Math.min(Math.max(read / safeTotal, 0), 1);
  const label =
    given ??
    (completed
      ? t('courses.completed')
      : read === 0
        ? t('courses.progress.none')
        : // Le pluriel est dans le texte : « 1 page lue », « 3 pages lues ».
          t('courses.progress', { read, total: safeTotal }));

  return (
    <>
      <div
        aria-valuemax={safeTotal}
        aria-valuemin={0}
        aria-valuenow={read}
        aria-valuetext={label}
        className="ol-progress"
        data-subject-tone={tone}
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
