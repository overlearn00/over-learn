import { defineConfig, devices } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * Tests de bout en bout, joués contre la base LOCALE (`supabase start`).
 *
 * Pourquoi contre une vraie base et non des bouchons : ce qu'on vérifie ici,
 * ce sont des règles qui vivent en Postgres (consentement, limite d'enfants,
 * verrouillage du code). Un bouchon prouverait seulement que le bouchon
 * répond ce qu'on lui a dit de répondre.
 */
loadLocalEnv();

const PORT = 3000;
const BASE_URL = `http://127.0.0.1:${PORT}`;

export default defineConfig({
  testDir: './e2e',
  // Un seul worker : les tests créent des comptes et touchent à l'heure
  // applicative. Les faire tourner en parallèle rendrait les échecs illisibles.
  workers: 1,
  fullyParallel: false,
  forbidOnly: Boolean(process.env.CI),
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : [['list']],
  timeout: 60_000,
  expect: { timeout: 10_000 },
  use: {
    baseURL: BASE_URL,
    locale: 'fr-FR',
    trace: 'retain-on-failure',
  },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
  webServer: {
    // `next start` et non `next dev` : on veut tester ce qui sera déployé.
    command: 'pnpm run start',
    url: BASE_URL,
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
  },
});
