import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

/**
 * Charge `apps/web/.env.local` dans l'environnement du lanceur de tests.
 *
 * Pourquoi ne pas écrire les clés ici : les clés de la pile locale sont
 * identiques sur toutes les machines, mais les recopier dans le dépôt
 * apprendrait la mauvaise habitude, et elles finiraient par diverger de ce que
 * `supabase status` affiche. En CI, le même fichier est écrit à partir du CLI.
 */
export function loadLocalEnv(): void {
  const path = join(process.cwd(), '.env.local');
  if (!existsSync(path)) return;

  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const trimmed = line.trim();
    if (trimmed.length === 0 || trimmed.startsWith('#')) continue;

    const separator = trimmed.indexOf('=');
    if (separator < 0) continue;

    const key = trimmed.slice(0, separator).trim();
    const value = trimmed.slice(separator + 1).trim();
    if (!(key in process.env)) process.env[key] = value;
  }
}
