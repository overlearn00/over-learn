import { defineConfig } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * Captures d'écran pour l'audit.
 *
 * Design v2 (phase G) : chaque écran aux quatre points de rupture du plan —
 * 375, 768, 1280 et 1440 — dans `docs/screens/design-v2/`. Les phases
 * précédentes ont leurs propres dossiers, pris en 375 et 1280.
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
  /*
    DEUX FAMILLES DE PROJETS, et un `testMatch` sur chacune.

    La phase G demande les QUATRE points de rupture du plan (375, 768, 1280,
    1440) pour la design v2. Les captures des phases précédentes, elles, ont été
    prises en 375 et 1280 et portent la largeur dans leur nom : les rejouer aux
    nouvelles tailles ajouterait des fichiers à des dossiers qui sont des
    archives. Chaque projet ne joue donc que les fichiers qui le concernent.
  */
  projects: [
    {
      name: '375',
      testMatch: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 375, height: 812 } },
    },
    {
      name: '768',
      testMatch: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 768, height: 1024 } },
    },
    {
      name: '1280',
      testMatch: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 1280, height: 900 } },
    },
    {
      name: '1440',
      testMatch: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 1440, height: 900 } },
    },
    {
      name: 'mobile',
      testIgnore: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 375, height: 812 } },
    },
    {
      name: 'desktop',
      testIgnore: /screens-design-v2\.spec\.ts/,
      use: { viewport: { width: 1280, height: 900 } },
    },
  ],
  webServer: {
    command: 'pnpm run start',
    url: BASE_URL,
    reuseExistingServer: true,
    timeout: 120_000,
  },
});
