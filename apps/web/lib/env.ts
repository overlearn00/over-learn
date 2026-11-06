/**
 * Point d'entrée UNIQUE des variables d'environnement.
 *
 * Pourquoi un seul fichier : Next.js n'inclut dans le bundle navigateur que les
 * variables préfixées NEXT_PUBLIC_. Centraliser la lecture permet à la règle
 * ESLint d'interdire `process.env` partout ailleurs, donc d'empêcher qu'une clé
 * secrète soit lue par mégarde depuis un composant client.
 */
function required(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Variable d'environnement manquante : ${name}. Voir .env.example.`);
  }
  return value;
}

function optional(name: string): string | undefined {
  return process.env[name] || undefined;
}

export const publicEnv = {
  supabaseUrl: () => required('NEXT_PUBLIC_SUPABASE_URL'),
  supabasePublishableKey: () => required('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY'),
} as const;

/** La page de preuve est fermée par défaut : elle se connecte à des comptes de démo. */
export const foundationsPageEnabled = (): boolean =>
  optional('OVERLEARN_FOUNDATIONS_PAGE') === 'enabled';

/** Comptes de démonstration de la base locale. Jamais définis en production. */
export const demoAccounts = () => ({
  parentA: {
    email: optional('OVERLEARN_DEMO_PARENT_A_EMAIL'),
    password: optional('OVERLEARN_DEMO_PARENT_A_PASSWORD'),
  },
  parentB: {
    email: optional('OVERLEARN_DEMO_PARENT_B_EMAIL'),
    password: optional('OVERLEARN_DEMO_PARENT_B_PASSWORD'),
  },
});

/**
 * Secret de signature des cookies applicatifs (verrou parental, enfant actif).
 *
 * Pourquoi un secret et pas un simple cookie : sans signature, un enfant qui
 * sait ouvrir les outils de développement écrit `deverrouille=1` et passe la
 * porte. Avec signature, il lui faudrait le secret, qui ne quitte pas le
 * serveur. Repli sur la clé secrète Supabase pour ne jamais démarrer sans
 * signature du tout.
 */
export const cookieSecret = (): string =>
  optional('OVERLEARN_COOKIE_SECRET') ?? required('SUPABASE_SECRET_KEY');

/**
 * URL publique de l'application, utilisée dans les liens envoyés par courriel.
 * Vercel fournit VERCEL_URL ; en local, 127.0.0.1:3000.
 */
export const appUrl = (): string => {
  const explicit = optional('OVERLEARN_APP_URL');
  if (explicit) return explicit.replace(/\/$/, '');
  const vercel = optional('VERCEL_URL');
  if (vercel) return `https://${vercel}`;
  return 'http://127.0.0.1:3000';
};

/** Cookies `secure` en production seulement : en local le site est en http. */
export const isProduction = (): boolean => process.env.NODE_ENV === 'production';
