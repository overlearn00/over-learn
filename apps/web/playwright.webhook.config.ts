import { defineConfig, devices } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * Tests du webhook Stripe, avec LEUR PROPRE serveur.
 *
 * Pourquoi une configuration séparée : ces tests ont besoin d'un serveur où
 * Stripe est configuré, alors que les autres parcours ont besoin du contraire
 * — l'écran d'abonnement doit pouvoir annoncer que le paiement n'est pas
 * branché. Les mélanger forcerait l'un des deux à mentir.
 *
 * La clé est fausse et commence par `sk_test_` : la signature du webhook se
 * vérifie hors ligne (c'est un HMAC du corps), donc elle suffit pour tester le
 * contrôle de signature et le comportement en cas d'échec d'appel à Stripe.
 * Elle ne permet évidemment pas de vérifier un vrai paiement, et ce n'est pas
 * ce qu'on cherche ici.
 */
loadLocalEnv();

const PORT = 3001;
const BASE_URL = `http://127.0.0.1:${PORT}`;

export const WEBHOOK_SECRET = 'whsec_test_overlearn_audit';

export default defineConfig({
  testDir: './e2e-webhook',
  workers: 1,
  fullyParallel: false,
  reporter: [['list']],
  timeout: 60_000,
  expect: { timeout: 10_000 },
  use: { baseURL: BASE_URL, trace: 'retain-on-failure' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
  webServer: {
    // `next start` directement : passer par `pnpm run start -- --port` fait
    // arriver le drapeau à pnpm, pas à Next.
    command: `pnpm exec next start --port ${PORT}`,
    url: BASE_URL,
    reuseExistingServer: false,
    timeout: 120_000,
    env: {
      ...(process.env as Record<string, string>),
      STRIPE_SECRET_KEY: 'sk_test_overlearn_audit_sans_compte_reel',
      STRIPE_WEBHOOK_SECRET: WEBHOOK_SECRET,
    },
  },
});
