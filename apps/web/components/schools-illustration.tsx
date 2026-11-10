/**
 * ILLUSTRATION DE LA PAGE ÉTABLISSEMENTS.
 *
 * Dessinée ici, en SVG, et pas achetée : la règle du plan design v2 est
 * « original SVG only, no stock photos ». Une photo de banque d'images se
 * reconnaît, et sur une page qui parle d'égalité des chances à un chef
 * d'établissement, elle dit le contraire du texte.
 *
 * Ce qu'elle montre : trois silhouettes d'élèves de tailles différentes,
 * autour d'un même bloc. Les trois teints viennent des tokens d'avatar — les
 * mêmes huit nuances que l'enfant choisit pour lui-même, donc la page publique
 * et le produit parlent de la même diversité.
 *
 * `aria-hidden` : elle n'ajoute rien à ce que le texte dit déjà. Une
 * description serait du bruit pour un lecteur d'écran, et une illustration
 * décorative qui s'annonce est une illustration qui dérange.
 *
 * Aucune valeur de couleur écrite ici : tout vient des variables CSS, donc
 * l'illustration suit le mode sombre sans seconde version.
 */
export function SchoolsIllustration() {
  return (
    <svg
      aria-hidden="true"
      className="ol-illustration-figure"
      role="presentation"
      viewBox="0 0 320 240"
      xmlns="http://www.w3.org/2000/svg"
    >
      {/* Le sol : une bande qui pose les trois silhouettes sur la même ligne. */}
      <rect
        fill="var(--color-surface-brand-subtle)"
        height="96"
        rx="16"
        width="280"
        x="20"
        y="112"
      />

      {/* Le livre ouvert, au centre : deux pages et une reliure. */}
      <path
        d="M160 96 L104 112 L104 184 L160 168 Z"
        fill="var(--color-surface-card)"
        stroke="var(--color-border-strong)"
        strokeWidth="3"
      />
      <path
        d="M160 96 L216 112 L216 184 L160 168 Z"
        fill="var(--color-surface-card)"
        stroke="var(--color-border-strong)"
        strokeWidth="3"
      />

      {/* Trois élèves : trois tailles, trois teints, une même attention. */}
      <g>
        <circle cx="62" cy="96" fill="var(--color-avatar-skin-6)" r="20" />
        <path d="M38 184 C38 146 86 146 86 184 Z" fill="var(--color-brand-primary)" />
      </g>
      <g>
        <circle cx="160" cy="56" fill="var(--color-avatar-skin-3)" r="24" />
        <path d="M132 96 C132 86 188 86 188 96 Z" fill="var(--color-brand-accent)" />
      </g>
      <g>
        <circle cx="258" cy="88" fill="var(--color-avatar-skin-1)" r="22" />
        <path d="M232 184 C232 142 284 142 284 184 Z" fill="var(--color-feedback-info-solid)" />
      </g>
    </svg>
  );
}
