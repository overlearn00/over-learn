import type { ContentStatus } from '@/lib/admin';

/**
 * L'adresse d'une liste filtrée.
 *
 * Le filtre vit dans l'URL et non dans un état de composant : la page reste
 * partageable (« regarde les trois exercices en relecture ») et le bouton de
 * retour du navigateur fait ce qu'on attend. Du coup, chaque action a besoin de
 * reconstruire cette adresse pour y revenir.
 *
 * Sans filtre, on rend le chemin NU, sans point d'interrogation orphelin :
 * sinon le message de confirmation ajouté ensuite donnerait `?&ok=…`.
 */
export function withFilters(
  path: string,
  filters: {
    status?: ContentStatus | undefined;
    subjectCode?: string | undefined;
    levelCode?: string | undefined;
  },
): string {
  const query = new URLSearchParams({
    ...(filters.status ? { statut: filters.status } : {}),
    ...(filters.subjectCode ? { matiere: filters.subjectCode } : {}),
    ...(filters.levelCode ? { niveau: filters.levelCode } : {}),
  }).toString();

  return query.length > 0 ? `${path}?${query}` : path;
}
