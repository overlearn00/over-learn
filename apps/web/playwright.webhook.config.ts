import { defineConfig, devices } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * Tests du PAIEMENT, avec leur propre serveur et un faux Stripe.
 *
 * Pourquoi une configuration séparée : ces tests ont besoin d'un serveur où
 * Stripe est configuré, alors que les autres parcours ont besoin du contraire
 * — l'écran d'abonnement doit pouvoir annoncer que le paiement n'est pas
 * branché. Les mélanger forcerait l'un des deux à mentir.
 *
 * La clé est fausse et commence par `sk_test_`. Les appels partent vers
 * `e2e-webhook/faux-stripe.mjs`, sur cette machine : rien ne sort. La signature du
 * webhook, elle, est la vraie vérification de la bibliothèque (un HMAC du corps).
 */
loadLocalEnv();

const PORT = 3001;
const BASE_URL = `http://127.0.0.1:${PORT}`;

const FAUX_STRIPE_PORT = 3002;
export const FAUX_STRIPE = `http://127.0.0.1:${FAUX_STRIPE_PORT}`;

export const WEBHOOK_SECRET = 'whsec_test_overlearn_audit';
export const CRON_SECRET = 'secret-de-test-de-la-tache-planifiee-overlearn';

export default defineConfig({
  testDir: './e2e-webhook',
  workers: 1,
  fullyParallel: false,
  reporter: [['list']],
  timeout: 60_000,
  expect: { timeout: 10_000 },
  use: { baseURL: BASE_URL, locale: 'fr-FR', trace: 'retain-on-failure' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
  webServer: [
    {
      command: 'node e2e-webhook/faux-stripe.mjs',
      url: FAUX_STRIPE,
      reuseExistingServer: false,
      env: { FAUX_STRIPE_PORT: String(FAUX_STRIPE_PORT) },
    },
    {
      // `next start` directement : passer par `pnpm run start -- --port` fait
      // arriver le drapeau à pnpm, pas à Next.
      command: `pnpm exec next start --port ${PORT}`,
      url: BASE_URL,
      reuseExistingServer: false,
      timeout: 120_000,
      env: {
        ...(process.env as Record<string, string>),
        OVERLEARN_APP_URL: BASE_URL,
        OVERLEARN_STRIPE_API_BASE: FAUX_STRIPE,
        STRIPE_SECRET_KEY: 'sk_test_overlearn_audit_sans_compte_reel',
        STRIPE_WEBHOOK_SECRET: WEBHOOK_SECRET,
        CRON_SECRET,
      },
    },
  ],
});
