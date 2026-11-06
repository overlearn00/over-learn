import { cookies } from 'next/headers';
import { createServerClient, type SupabaseClient } from '@over-learn/db';

/**
 * Le type cookie de Next.js est plus strict (et interne) que notre interface
 * portable. On le ramène à la forme qui nous intéresse, en un seul endroit,
 * plutôt que de laisser fuir un type interne dans tout le code.
 */
type MutableCookieStore = {
  set(name: string, value: string, options?: Record<string, unknown>): void;
};

/** Client lié à la session du visiteur, soumis à la RLS. */
export async function getServerClient(): Promise<SupabaseClient> {
  const store = await cookies();
  return createServerClient({
    getAll: () => store.getAll().map(({ name, value }) => ({ name, value })),
    set: (name, value, options) => {
      try {
        (store as unknown as MutableCookieStore).set(name, value, options);
      } catch {
        // Écriture impossible pendant le rendu d'un composant serveur : sans effet ici.
      }
    },
  });
}
