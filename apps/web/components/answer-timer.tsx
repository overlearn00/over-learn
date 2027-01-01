'use client';

import { useEffect, useRef } from 'react';

/** La question à l'écran et l'instant où elle a été posée. */
let asked: { question: string; at: number } | null = null;

/**
 * LE TEMPS PASSÉ SUR LA QUESTION, envoyé avec la réponse.
 *
 * Même sens que sur iOS (`ChildStore`) et Android (`SerieViewModel`) : il démarre
 * quand la question s'affiche, et repart après chaque essai raté. Il ne repart ni
 * quand on valide sans choix, ni quand on va relire le texte : `asked` vit hors du
 * composant, que la page recrée dans ces deux cas.
 *
 * `question` nomme la question ET l'essai. Sans JavaScript, le champ part vide et
 * la base s'en passe.
 */
export function AnswerTimer({ question }: { question: string }) {
  const field = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (asked?.question !== question) asked = { question, at: Date.now() };
    const { at } = asked;

    const form = field.current?.form;
    const write = (event: FormDataEvent) =>
      event.formData.set('elapsed_ms', String(Date.now() - at));
    form?.addEventListener('formdata', write);
    return () => form?.removeEventListener('formdata', write);
  }, [question]);

  return <input name="elapsed_ms" ref={field} type="hidden" />;
}
