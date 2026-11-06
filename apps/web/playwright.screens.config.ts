import { defineConfig } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * Captures d'écran pour l'audit : chaque écran en 375 px (téléphone) et en
 * 1280 px (ordinateur), déposées dans `docs/screens/phase-1/`.
 *
 * Configuration séparée de `playwright.config.ts` : ce n'est pas un test, rien
 * n'est vérifié ici. Le mélanger aux tests rendrait leur échec ambigu — « la
 * capture a-t-elle raté, ou la règle ? ».
 */
loadLocalEnv();

const PORT = 3000;
const BASE_URL = `http://127.0.0.1:${PORT}`;

export default defineConfig({
  testDir: './e2e-screens',
  workers: 1,
  fullyParallel: false,
  reporter: [['list']],
  timeout: 180_000,
  use: { baseURL: BASE_URL, locale: 'fr-FR' },
  projects: [
    { name: 'mobile', use: { viewport: { width: 375, height: 812 } } },
    { name: 'desktop', use: { viewport: { width: 1280, height: 900 } } },
  ],
  webServer: {
    command: 'pnpm run start',
    url: BASE_URL,
    reuseExistingServer: true,
    timeout: 120_000,
  },
});
