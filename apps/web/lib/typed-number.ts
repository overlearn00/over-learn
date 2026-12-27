/**
 * UN NOMBRE TAPÉ, ou la clé du refus.
 *
 * `Number('')` vaut zéro : un champ vidé écrivait donc une valeur que personne
 * n'avait tapée. Même lecture et mêmes messages que dans les applications.
 */
const NUMBER = /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/u;

export type TypedNumber = { value: number } | { refusal: string };

export function typedNumber(raw: FormDataEntryValue | null): TypedNumber {
  const typed = String(raw ?? '').trim();
  if (typed.length === 0) return { refusal: 'common.required' };

  const number = typed.replace(',', '.');
  return NUMBER.test(number) ? { value: Number(number) } : { refusal: 'error.generic' };
}
