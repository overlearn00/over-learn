'use client';

import { useActionState } from 'react';
import { EMPTY_FORM_STATE, type FormState } from '@/lib/form-state';

/**
 * Un formulaire qui GARDE la saisie quand l'enregistrement est refusé.
 *
 * `value` et `checked` rendent ce qui vient d'être tapé s'il y a eu un refus,
 * sinon ce qui est enregistré. Les champs se placent dans un
 * `<Fragment key={state.revision}>` : sans clé qui change, React garde le noeud
 * monté, et `defaultValue` ne vaut que pour le premier rendu.
 */
export function useKeptForm(send: (previous: FormState, formData: FormData) => Promise<FormState>) {
  const [state, action] = useActionState(send, EMPTY_FORM_STATE);

  return {
    state,
    action,
    value: (name: string, stored: string): string => state.values[name] ?? stored,
    checked: (name: string, stored: boolean): boolean =>
      name in state.values ? state.values[name] === '1' : stored,
  };
}
