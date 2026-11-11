import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium, expect, test, type BrowserContext, type Page } from '@playwright/test';
import lighthouse from 'lighthouse';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
} from '../e2e/helpers';

/**
 * ACCESSIBILITÉ : LA NOTE DE LIGHTHOUSE SUR LES QUATRE ÉCRANS DU PLAN.
 *
 * Plancher : 95. C'est le chiffre du plan design v2, et il est atteignable —
 * la note d'accessibilité de Lighthouse ne mesure pas le jugement (un libellé
 * juste, un ordre de lecture sensé) mais les fautes mécaniques : contraste
 * insuffisant, bouton sans nom accessible, champ sans étiquette, titres qui
 * sautent un niveau. Aucune de ces quatre-là ne se discute.
 *
 * CE QUE CETTE MESURE NE DIT PAS, et qu'il faut se rappeler en lisant le
 * rapport : une page peut obtenir 100 et rester impraticable au clavier. Les
 * parcours au clavier sont vérifiés ailleurs, par les scénarios Playwright.
 *
 * COMMENT LA SESSION ARRIVE JUSQU'À LIGHTHOUSE. Lighthouse ouvre son propre
 * onglet dans le navigateur qu'on lui désigne par son port de débogage. Un
 * contexte Playwright ordinaire est cloisonné comme une fenêtre privée : son
 * cookie de session ne serait pas visible depuis cet onglet. On lance donc un
 * contexte PERSISTANT — le profil par défaut du navigateur — et on demande à
 * Lighthouse de ne pas vider le stockage (`disableStorageReset`), sans quoi il
 * déconnecterait la famille avant de mesurer.
 */

const ROOT = join(process.cwd(), '..', '..');
const REPORT = join(ROOT, 'docs', 'screens', 'design-v2');
const PORT = 9333;
const MINIMUM = 95;
const PIN = '4815';
const CHILD = 'Lina';
const LEVEL = '4e';

interface Measure {
  name: string;
  url: string;
  score: number;
  failures: string[];
}

async function measure(url: string, name: string): Promise<Measure> {
  const result = await lighthouse(url, {
    port: PORT,
    output: 'json',
    logLevel: 'error',
    onlyCategories: ['accessibility'],
    // Sans cela, Lighthouse vide cookies et stockage avant de charger : la
    // famille serait déconnectée et l'on mesurerait l'écran de connexion.
    disableStorageReset: true,
  });

  if (!result?.lhr) throw new Error(`Lighthouse n'a rien rendu pour ${url}`);

  const score = Math.round((result.lhr.categories.accessibility?.score ?? 0) * 100);
  const failures = Object.values(result.lhr.audits)
    .filter(
      (audit) =>
        audit.score !== null && audit.score < 1 && audit.scoreDisplayMode !== 'notApplicable',
    )
    .map((audit) => `${audit.id} — ${audit.title}`);

  return { name, url, score, failures };
}

test('accessibilité des quatre écrans du plan', async ({ baseURL }) => {
  const profile = mkdtempSync(join(tmpdir(), 'overlearn-lighthouse-'));
  const context: BrowserContext = await chromium.launchPersistentContext(profile, {
    args: [`--remote-debugging-port=${PORT}`],
    locale: 'fr-FR',
    viewport: { width: 1280, height: 900 },
  });

  const page: Page = context.pages()[0] ?? (await context.newPage());
  const base = baseURL ?? 'http://127.0.0.1:3000';

  // ------------------------------------------------- le décor d'une famille
  const email = uniqueEmail('lighthouse');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, LEVEL);

  await page.goto(`${base}/qui-joue`);
  await page.getByRole('button', { name: new RegExp(CHILD) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible({
    timeout: 15_000,
  });

  /*
    UN EXERCICE OUVERT : l'écran d'exercice n'a pas d'adresse fixe, il faut une
    série en cours.

    On prend le PREMIER bouton de départ de l'écran d'entraînement, quel qu'il
    soit — « Commencer le test » de positionnement pour un enfant qui vient
    d'arriver, ou « Commencer » d'une matière. Viser « Français » nommément
    supposait qu'il reste des exercices publiés à ce niveau dans cette matière ;
    quand ce n'était pas le cas, la carte n'avait pas de bouton et le clic
    attendait jusqu'au bout du temps imparti sans rien dire.

    Les attentes sont bornées à quinze secondes : un écran qui ne vient pas doit
    le dire tout de suite, pas au bout de dix minutes.
  */
  await page.goto(`${base}/enfant/entrainement`);
  const start = page.getByRole('button', { name: /Commencer/ }).first();
  await expect(start, "aucun exercice à commencer sur l'écran d'entraînement").toBeVisible({
    timeout: 15_000,
  });
  await start.click();
  await expect(page.getByText('Question 1 sur')).toBeVisible({ timeout: 15_000 });
  const exerciseUrl = page.url();

  // L'espace parent demande le code : une fois ouvert, l'adresse se mesure.
  await page.goto(`${base}/espace-parent`);
  await unlockWithPin(page, PIN);
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible({ timeout: 15_000 });

  // ------------------------------------------------------------- la mesure
  const measures: Measure[] = [];
  for (const target of [
    { name: "Page d'accueil publique", url: `${base}/` },
    { name: "Accueil de l'élève", url: `${base}/enfant` },
    { name: 'Exercice en cours', url: exerciseUrl },
    { name: 'Espace parent', url: `${base}/espace-parent` },
  ]) {
    measures.push(await measure(target.url, target.name));
  }

  await context.close();

  // ------------------------------------------------------------- le rapport
  mkdirSync(REPORT, { recursive: true });
  const lines = [
    '# Accessibilité — Lighthouse (phase G)',
    '',
    `Mesuré le ${new Date().toISOString().slice(0, 10)} sur la base locale, plancher du plan : ${MINIMUM}/100.`,
    '',
    '| Écran | Note | Points perdus |',
    '| --- | --- | --- |',
    ...measures.map(
      (m) =>
        `| ${m.name} | ${m.score}/100 | ${m.failures.length === 0 ? '—' : m.failures.join(' · ')} |`,
    ),
    '',
    'Reproduire : `pnpm lighthouse` (base locale montée, `supabase start`).',
    '',
    'Ce que cette note ne dit pas : elle mesure les fautes mécaniques (contraste, nom accessible, étiquette, ordre des titres), pas le jugement. Les parcours au clavier sont vérifiés par les scénarios Playwright.',
    '',
  ];
  writeFileSync(join(REPORT, 'accessibilite.md'), `${lines.join('\n')}\n`);

  for (const m of measures) {
    expect(m.score, `${m.name} : ${m.failures.join(' · ')}`).toBeGreaterThanOrEqual(MINIMUM);
  }
});
