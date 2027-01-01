'use client';

import { useFormStatus } from 'react-dom';

/**
 * LE BOUTON QUI ENVOIE, ET QUI N'ENVOIE QU'UNE FOIS.
 *
 * Pendant l'envoi, un second clic ou une touche Entrée ne part pas : deux envois
 * d'une même réponse consommaient les deux essais d'un enfant.
 *
 * `aria-disabled` et non `disabled` : un bouton désactivé perd le focus, et le
 * lecteur d'écran repart du haut de la page. Ici il reste où il est, et se dit
 * indisponible. Sans JavaScript, le formulaire part comme avant.
 */
export function SubmitButton({
  label,
  className,
  disabled,
  describedBy,
  intent,
}: {
  label: string;
  className: string;
  disabled: boolean;
  describedBy?: string | undefined;
  intent?: string | undefined;
}) {
  const { pending } = useFormStatus();

  return (
    <button
      aria-describedby={describedBy}
      aria-disabled={pending || undefined}
      className={className}
      disabled={disabled}
      onClick={(event) => {
        if (pending) event.preventDefault();
      }}
      {...(intent === undefined ? {} : { name: 'intent', value: intent })}
      type="submit"
    >
      {label}
    </button>
  );
}
