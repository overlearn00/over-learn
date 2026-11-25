import type { SubjectTone } from '@/lib/subject-tone';

/**
 * ANNEAU DE PROGRESSION — une matière, dans l'espace parent.
 *
 * Pourquoi un anneau et pas la barre de l'élève : le parent lit plusieurs
 * matières côte à côte, sur une carte par enfant. Trois barres empilées dans
 * une carte étroite se lisent comme un tableau ; trois anneaux se comparent
 * d'un regard.
 *
 * Ce qu'il montre : la part des questions TROUVÉES parmi celles qui ont été
 * commencées, telle que la compte `child_metrics`. L'anneau ne porte jamais
 * l'information seul : le nom de la matière et la phrase « 3 bonnes réponses
 * sur 5 » sont écrits dessous, et l'ensemble a un rôle `img` avec cette phrase
 * comme nom — un lecteur d'écran n'a pas à deviner un dessin.
 *
 * Les couleurs viennent des tokens de la piste de progression, les mêmes que la
 * barre de l'élève : un seul vocabulaire visuel pour « avancement ». Les
 * nombres du `viewBox` sont des coordonnées de dessin, pas des tailles : la
 * taille de l'anneau est posée par la classe.
 */
export function ProgressRing({
  value,
  total,
  label,
  caption,
  tone,
}: {
  /** Questions trouvées. */
  value: number;
  /** Questions commencées. 0 = matière pas encore commencée. */
  total: number;
  /** Nom de la matière. */
  label: string;
  /** La même information en mots (« 3 bonnes réponses sur 5 »). */
  caption: string;
  /** Teinte de la matière : le même vocabulaire que la barre de l'élève. */
  tone?: SubjectTone | undefined;
}) {
  const ratio = total > 0 ? Math.min(Math.max(value / total, 0), 1) : 0;
  // Circonférence d'un cercle de rayon 16, arrondie : la longueur du trait
  // tracé est la part de cette circonférence.
  const circumference = 100.53;

  return (
    <figure
      aria-label={`${label} · ${caption}`}
      className="ol-ring"
      data-subject-tone={tone}
      role="img"
    >
      <svg aria-hidden="true" className="ol-ring__svg" viewBox="0 0 40 40">
        <circle className="ol-ring__track" cx="20" cy="20" r="16" />
        {/* Rien à tracer quand rien n'est trouvé : un trait de longueur nulle
            à bout arrondi dessinerait quand même un point, qui se lit comme
            un début de progression. */}
        {ratio > 0 ? (
          <circle
            className="ol-ring__fill"
            cx="20"
            cy="20"
            r="16"
            strokeDasharray={`${ratio * circumference} ${circumference}`}
          />
        ) : null}
      </svg>
      <figcaption className="ol-ring__caption">
        <span className="ol-ring__label">{label}</span>
        <span className="ol-ring__meta">{caption}</span>
      </figcaption>
    </figure>
  );
}
