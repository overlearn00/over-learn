import { defineConfig, devices } from '@playwright/test';

/**
 * TEST DE FUMÉE — joué contre le site RÉELLEMENT EN LIGNE, après `deploy`.
 *
 * Pourquoi ce fichier existe, et pourquoi les 143 parcours de
 * `playwright.config.ts` ne suffisaient pas.
 *
 * Ces 143 parcours tournent sur un ARBRE UNIQUE : le web et la base du même
 * commit, sur une base jetable fraîche. Ils prouvent que le code est cohérent
 * AVEC LUI-MÊME. Ils ne peuvent pas prouver que l'application en ligne est
 * cohérente avec la base en ligne, parce que ce sont deux versions
 * différentes, et qu'aucun test sur un seul arbre ne voit un décalage entre
 * deux.
 *
 * Le 2026-12-02, ce décalage a duré quatre fusions : la base de recette avait
 * les lots 1 à 3, le web était resté la construction de la PR 38. Tout était
 * vert (ADR 0056, section « Correctif du 2026-12-02 »). Deux parcours étaient
 * cassés en ligne, et personne ne pouvait le savoir sans ouvrir le site à la
 * main.
 *
 * Ce que ce fichier joue, et rien de plus : les deux gestes qui touchent la
 * frontière web ↔ base déplacée par ces lots. Il n'est pas une seconde suite
 * de recette — il est l'alarme qui dit « la base et l'application ne se
 * parlent plus ».
 *
 * TROIS GARDE-FOUS, parce que ce test écrit sur un vrai site :
 *
 *   1. l'adresse vient de `FUMEE_BASE_URL` et doit figurer dans la liste
 *      blanche ci-dessous. Un jour où un domaine de production existera, ce
 *      test refusera de s'y lancer au lieu d'y créer des enfants ;
 *   2. aucune clé secrète. Le test ne voit que ce qu'un parent voit, par
 *      l'interface. La clé `service_role` ne quitte jamais le serveur, et un
 *      test de fumée n'est pas une raison d'en sortir ;
 *   3. il crée l'enfant qu'il supprime. Il ne touche JAMAIS une donnée qu'il
 *      n'a pas écrite lui-même — la famille de recette peut servir à autre
 *      chose, et Aïda peut travailler en même temps.
 */

const BASE_URL = process.env.FUMEE_BASE_URL;

/**
 * Les seules adresses où ce test a le droit d'écrire.
 *
 * Volontairement une liste de domaines EXACTS et non un motif : un motif du
 * genre « tout ce qui contient over-learn » attraperait le domaine de
 * production le jour où il existera.
 */
const AUTORISEES = ['https://over-learn.vercel.app'];

if (!BASE_URL) {
  throw new Error(
    "FUMEE_BASE_URL est requis : l'adresse du site à vérifier, par exemple https://over-learn.vercel.app.",
  );
}

if (!AUTORISEES.includes(BASE_URL.replace(/\/$/, ''))) {
  throw new Error(
    `FUMEE_BASE_URL vaut « ${BASE_URL} », qui n'est pas dans la liste des adresses autorisées (${AUTORISEES.join(', ')}). ` +
      "Ce test CRÉE et SUPPRIME des données : il refuse de se lancer sur une adresse qu'on ne lui a pas désignée. " +
      'Pour en ajouter une, modifier ce fichier — pas une variable.',
  );
}

export default defineConfig({
  testDir: './e2e-fumee',
  // Un seul parcours, un seul coureur : il écrit sur un site partagé.
  workers: 1,
  fullyParallel: false,
  forbidOnly: Boolean(process.env.CI),
  // Une seule reprise. Au-delà, ce n'est plus un réseau lent : c'est le défaut
  // que ce test est là pour voir.
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : [['list']],
  // Plus large que les tests locaux : un site en ligne a de la latence, et une
  // première requête réveille parfois une fonction serverless froide.
  timeout: 120_000,
  expect: { timeout: 20_000 },
  use: {
    baseURL: BASE_URL,
    locale: 'fr-FR',
    trace: 'retain-on-failure',
  },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
  // AUCUN `webServer` : le site est déjà en ligne, c'est tout l'objet du test.
});
