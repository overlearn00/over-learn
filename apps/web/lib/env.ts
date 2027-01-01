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

/** Cookies `secure` en production seulement : en local le site est en http. */
export const isProduction = (): boolean => process.env.NODE_ENV === 'production';

export const publicEnv = {
  supabaseUrl: () => required('NEXT_PUBLIC_SUPABASE_URL'),
  supabasePublishableKey: () => required('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY'),
} as const;

/** La page de preuve est fermée par défaut : elle se connecte à des comptes de démo. */
export const foundationsPageEnabled = (): boolean =>
  optional('OVERLEARN_FOUNDATIONS_PAGE') === 'enabled';

/**
 * APERÇU DE L'ESPACE PROFESSEUR (design v1).
 *
 * Fermé par défaut. Ce n'est pas une porte de sécurité — la page n'affiche que
 * des données inventées et n'écrit rien — mais un interrupteur de chantier :
 * deux maquettes d'une fonction de la V2 ne doivent pas être joignables dans un
 * produit livré, et surtout pas par un parent qui en conclurait que le tutorat
 * existe.
 *
 * Le jour où l'espace professeur devient un vrai parcours, ce drapeau et la
 * page disparaissent ensemble.
 */
export const tutorPreviewEnabled = (): boolean => optional('OVERLEARN_TUTOR_PREVIEW') === 'enabled';

/**
 * APERÇU DES COULEURS (couleur et thème).
 *
 * Fermé par défaut, hors de toute navigation, et ce n'est pas une porte de
 * sécurité : la page n'affiche que des pastilles et n'écrit rien. C'est un
 * plan de travail pour Aïda.
 *
 * Il existe parce que la charte v2 a quatre couleurs, dont une — le corail —
 * est réservée au bouton qui fait avancer. Il en reste trois pour tout
 * distinguer, et cela se voit à trois endroits précis que cette page montre
 * côte à côte, en clair et en sombre. Les décisions qui y sont posées
 * demandent une couleur qui n'existe pas encore : elles ne s'inventent pas
 * dans le code.
 */
export const colourPreviewEnabled = (): boolean =>
  optional('OVERLEARN_COLOUR_PREVIEW') === 'enabled';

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
 * serveur.
 *
 * En PRODUCTION, un secret dédié est exigé, d'au moins 32 octets. Le repli sur
 * la clé secrète Supabase a été retiré : réutiliser la clé qui contourne la
 * RLS pour signer des cookies mélange deux rôles sans rapport. On ne peut plus
 * la changer (rotation, fuite) sans invalider tous les cookies, ni changer la
 * signature sans toucher à la clé la plus sensible du projet. Et une seule
 * fuite coûterait alors deux fois.
 *
 * Hors production, le repli reste, pour qu'une base locale fraîchement montée
 * démarre sans réglage supplémentaire.
 */
const MINIMUM_SECRET_BYTES = 32;

export const cookieSecret = (): string => {
  const explicit = optional('OVERLEARN_COOKIE_SECRET');

  if (isProduction()) {
    if (!explicit) {
      throw new Error(
        'OVERLEARN_COOKIE_SECRET est obligatoire en production : il signe le verrou parental et le choix du profil enfant. Générer une valeur aléatoire (openssl rand -base64 48).',
      );
    }
    const bytes = new TextEncoder().encode(explicit).length;
    if (bytes < MINIMUM_SECRET_BYTES) {
      throw new Error(
        `OVERLEARN_COOKIE_SECRET fait ${bytes} octets : il en faut au moins ${MINIMUM_SECRET_BYTES}. Un secret court se retrouve hors ligne, et la signature ne vaut alors plus rien.`,
      );
    }
    return explicit;
  }

  return explicit ?? required('SUPABASE_SECRET_KEY');
};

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

/**
 * STRIPE, EN MODE TEST.
 *
 * Les deux valeurs sont OPTIONNELLES, volontairement. Tant qu'elles manquent,
 * le paiement est simplement indisponible : l'écran le dit, et le reste de
 * l'application fonctionne. Les rendre obligatoires empêcherait de démarrer le
 * projet en local et ferait échouer la CI pour une fonction qui n'est pas
 * encore branchée.
 *
 * La clé secrète ne quitte jamais le serveur : aucune n'est préfixée
 * NEXT_PUBLIC_, et la barrière « rien en dur » refuse qu'elle le soit un jour.
 */
export const stripeSecretKey = (): string | undefined => optional('STRIPE_SECRET_KEY');

export const stripeWebhookSecret = (): string | undefined => optional('STRIPE_WEBHOOK_SECRET');

/**
 * LE FAUX STRIPE DES TESTS. Une adresse de CETTE machine, et aucune autre : une
 * variable mal posée ne doit pas pouvoir envoyer la clé secrète ailleurs.
 */
export const stripeApiBase = (): URL | undefined => {
  const value = optional('OVERLEARN_STRIPE_API_BASE');
  if (!value) return undefined;
  const url = new URL(value);
  if (url.hostname !== '127.0.0.1') {
    throw new Error("OVERLEARN_STRIPE_API_BASE ne sert qu'aux tests : 127.0.0.1 seulement.");
  }
  return url;
};

/**
 * Le secret de la tâche planifiée qui rattrape les résiliations. `CRON_SECRET` est le
 * nom que Vercel emploie. Absent ou trop court, le point d'entrée reste fermé.
 */
export const cronSecret = (): string | undefined => {
  const value = optional('CRON_SECRET');
  return value && new TextEncoder().encode(value).length >= MINIMUM_SECRET_BYTES
    ? value
    : undefined;
};

/** Le paiement est-il branché ? Un écran honnête doit pouvoir répondre non. */
export const stripeIsConfigured = (): boolean => Boolean(stripeSecretKey());
