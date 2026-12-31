/**
 * Fabriques de clients Supabase.
 *
 * Trois clients, trois niveaux de droit :
 *  - navigateur : clé publiable, soumis à la RLS ;
 *  - serveur    : clé publiable + cookies de session, soumis à la RLS ;
 *  - service    : clé secrète, CONTOURNE la RLS, serveur uniquement.
 *
 * La clé secrète n'est jamais exposée : elle ne porte pas le préfixe
 * NEXT_PUBLIC_, donc Next.js ne peut pas l'inclure dans un bundle client, et
 * `createServiceClient()` lève une erreur si on l'appelle dans un navigateur.
 */
import {
  createBrowserClient as createSsrBrowserClient,
  createServerClient as createSsrServerClient,
} from '@supabase/ssr';
import { createClient } from '@supabase/supabase-js';
import type { SupabaseClient as GenericSupabaseClient } from '@supabase/supabase-js';
import type { Database } from './database.types';

export type SupabaseClient = GenericSupabaseClient<Database>;

export interface CookieStore {
  getAll(): { name: string; value: string }[];
  set?(name: string, value: string, options?: Record<string, unknown>): void;
}

function requiredEnv(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(
      `Variable d'environnement manquante : ${name}. Copier .env.example vers .env.local.`,
    );
  }
  return value;
}

function publicConfig(): { url: string; key: string } {
  return {
    url: requiredEnv('NEXT_PUBLIC_SUPABASE_URL'),
    key: requiredEnv('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY'),
  };
}

export function createBrowserClient(): SupabaseClient {
  const { url, key } = publicConfig();
  return createSsrBrowserClient<Database>(url, key);
}

/**
 * Client navigateur dont l'adresse et la clé sont PASSÉES, au lieu d'être lues
 * dans l'environnement.
 *
 * Pourquoi cette variante existe. `publicConfig()` lit
 * `process.env[nom]` — un accès DYNAMIQUE. Next.js ne remplace que les accès
 * ÉCRITS EN DUR (`process.env.NEXT_PUBLIC_…`) lors de la construction du
 * bundle navigateur : dans un composant client, `process.env` est donc vide et
 * `createBrowserClient()` lève « variable d'environnement manquante ». L'erreur
 * n'apparaît qu'à l'exécution, dans le navigateur, et c'est un test de bout en
 * bout qui l'a trouvée.
 *
 * Un composant client reçoit donc ces deux valeurs de la page qui le rend. La
 * clé publiable est publique par construction — c'est la RLS qui protège les
 * données, jamais le secret de cette clé.
 */
export function createBrowserClientWith(url: string, key: string): SupabaseClient {
  return createSsrBrowserClient<Database>(url, key);
}

export function createServerClient(cookies: CookieStore): SupabaseClient {
  const { url, key } = publicConfig();
  return createSsrServerClient<Database>(url, key, {
    cookies: {
      getAll: () => cookies.getAll(),
      setAll: (list) => {
        for (const { name, value, options } of list) cookies.set?.(name, value, options);
      },
    },
  });
}

/** Client sans session ni cookie : il ne lit que ce qu'un visiteur peut lire, et ne garde rien. */
export function createAnonClient(): SupabaseClient {
  const { url, key } = publicConfig();
  return createClient<Database>(url, key, { auth: { persistSession: false } });
}

/**
 * Client lié à un jeton d'accès reçu dans une requête, sans cookie ni session
 * gardée : la RLS et `is_staff()` voient la personne à qui ce jeton appartient.
 *
 * Il ne PROUVE rien à lui seul. L'appelant fait valider le jeton par
 * `auth.getUser(token)` avant de s'en servir.
 */
export function createTokenClient(token: string): SupabaseClient {
  const { url, key } = publicConfig();
  return createClient<Database>(url, key, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
}

/** Contourne la RLS. Jamais importé depuis un composant client. */
export function createServiceClient(): SupabaseClient {
  if (typeof window !== 'undefined') {
    throw new Error(
      'createServiceClient() a été appelé dans un navigateur. La clé secrète ne doit jamais quitter le serveur.',
    );
  }
  return createClient<Database>(
    requiredEnv('NEXT_PUBLIC_SUPABASE_URL'),
    requiredEnv('SUPABASE_SECRET_KEY'),
    { auth: { persistSession: false } },
  );
}

/** Client authentifié par mot de passe, utilisé par la page de preuve et les tests. */
export async function createSignedInClient(
  email: string,
  password: string,
): Promise<{ client: SupabaseClient; userId: string }> {
  const { url, key } = publicConfig();
  const client = createClient<Database>(url, key, { auth: { persistSession: false } });
  const { data, error } = await client.auth.signInWithPassword({ email, password });
  if (error || !data.user) {
    throw new Error(
      `Connexion impossible pour ${email} : ${error?.message ?? 'utilisateur absent'}`,
    );
  }
  return { client, userId: data.user.id };
}
