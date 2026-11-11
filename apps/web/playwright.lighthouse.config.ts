import { defineConfig } from '@playwright/test';
import { loadLocalEnv } from './e2e/local-env';

/**
 * ACCESSIBILITÉ MESURÉE PAR LIGHTHOUSE — phase G.
 *
 * Configuration séparée, et jouée à la main (`pnpm lighthouse`), pour deux
 * raisons :
 *
 *  1. ce n'est pas un test de régression. Lighthouse installe son propre
 *     navigateur de mesure, ouvre chaque page deux fois et prend une minute par
 *     écran : le mettre dans la CI de chaque pull request mangerait les minutes
 *     d'un dépôt privé pour une note qui ne bouge qu'avec le design ;
 *  2. il lui faut une SESSION. Les quatre écrans demandés par le plan ne sont
 *     pas tous publics : l'accueil de l'élève et l'espace parent demandent un
 *     compte, un enfant et le code parental. Playwright monte ce décor, puis
 *     laisse Lighthouse mesurer dans le même navigateur.
 *
 * Un seul projet, en 1280 : Lighthouse impose de toute façon sa propre
 * émulation d'écran (un Moto G Power, en mobile), et c'est elle qui compte dans
 * la note.
 */
loadLocalEnv();

const PORT = 3000;
const BASE_URL = `http://127.0.0.1:${PORT}`;

export default defineConfig({
  testDir: './e2e-lighthouse',
  workers: 1,
  fullyParallel: false,
  reporter: [['list']],
  // Quatre écrans mesurés deux fois (mobile et ordinateur) : large, parce
  // qu'une mesure lente n'est pas une mesure ratée.
  timeout: 600_000,
  use: { baseURL: BASE_URL, locale: 'fr-FR' },
  projects: [{ name: 'lighthouse', use: { viewport: { width: 1280, height: 900 } } }],
  webServer: {
    command: 'pnpm run start',
    url: BASE_URL,
    reuseExistingServer: true,
    timeout: 120_000,
  },
});
