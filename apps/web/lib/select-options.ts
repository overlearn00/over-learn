export interface SelectOption {
  value: string;
  label: string;
}

/**
 * Les options d'une liste, plus la valeur enregistrée si elle n'y est pas.
 *
 * Elle porte son code pour libellé : c'est un filet. Un écran qui sait la
 * nommer la met lui-même dans ses options.
 */
export function withStoredOption(
  options: SelectOption[],
  stored: string | undefined,
): SelectOption[] {
  if (!stored || options.some((option) => option.value === stored)) return options;
  return [...options, { value: stored, label: stored }];
}
