import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { test } from '@playwright/test';

/**
 * CAPTURES DE LA PAGE D'ACCUEIL, 375 px, CLAIR ET SOMBRE.
 *
 * Le retour des familles portait sur cette page précise, sur un téléphone, en
 * mode sombre : « à partir des tarifs, tout est indigo ». Les deux captures
 * sont donc la pièce à comparer avant et après — c'est ce que la description
 * de la demande d'intégration doit montrer.
 *
 * Ce n'est pas un test : rien n'est vérifié ici.
 *
 * LE MODE EST POSÉ PAR LE COOKIE DU PRODUIT, et non par `emulateMedia` : c'est
 * le chemin qu'emprunte un parent qui a choisi son thème, et c'est celui qu'il
 * faut montrer. Une émulation de `prefers-color-scheme` montrerait l'ancien
 * comportement, celui d'avant ce réglage.
 *
 * On pose le cookie plutôt que de cliquer dans la liste : à 375 px, le choix du
 * thème est replié derrière le bouton du menu, comme la langue. Le dérouler
 * pour le refermer avant la capture n'ajouterait rien — ce que la capture doit
 * montrer, c'est la page, pas le menu. Le parcours au clic, lui, est vérifié
 * par `e2e/18-theme.spec.ts`.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'couleur-et-theme');

const MODES: readonly { theme: string; name: string }[] = [
  { theme: 'light', name: 'clair' },
  { theme: 'dark', name: 'sombre' },
];

test('captures de la page de vente, clair et sombre', async ({ page, baseURL }, testInfo) => {
  // Une seule largeur : celle du retour. Les autres points de rupture ont leur
  // propre jeu de captures (`screens-design-v2.spec.ts`).
  test.skip(testInfo.project.name !== 'mobile', 'capture en 375 px seulement');

  mkdirSync(DIRECTORY, { recursive: true });
  await page.setViewportSize({ width: 375, height: 812 });

  for (const mode of MODES) {
    await page.context().clearCookies({ name: 'ol_theme' });
    await page
      .context()
      .addCookies([
        { name: 'ol_theme', value: mode.theme, url: baseURL ?? 'http://127.0.0.1:3000' },
      ]);
    await page.goto('/');

    // Les sections sont longues : la capture entière, sinon on ne voit pas le
    // rythme des bandes, qui est tout l'objet de la comparaison.
    await page.screenshot({
      fullPage: true,
      path: join(DIRECTORY, `apres-accueil-375-${mode.name}.png`),
    });
  }
});
