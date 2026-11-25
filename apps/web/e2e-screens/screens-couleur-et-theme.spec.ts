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
 * LE MODE EST FORCÉ PAR LE RÉGLAGE DU PRODUIT, et non par `emulateMedia` :
 * c'est le chemin qu'un parent emprunte (le choix dans la barre du site, donc
 * un cookie, donc `data-theme` posé par le serveur), et c'est celui qu'il faut
 * montrer. Une émulation de `prefers-color-scheme` prouverait l'ancien
 * comportement.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'couleur-et-theme');

const MODES: readonly { theme: string; name: string }[] = [
  { theme: 'light', name: 'clair' },
  { theme: 'dark', name: 'sombre' },
];

test('captures de la page de vente, clair et sombre', async ({ page }, testInfo) => {
  // Une seule largeur : celle du retour. Les autres points de rupture ont leur
  // propre jeu de captures (`screens-design-v2.spec.ts`).
  test.skip(testInfo.project.name !== 'mobile', 'capture en 375 px seulement');

  mkdirSync(DIRECTORY, { recursive: true });
  await page.setViewportSize({ width: 375, height: 812 });

  for (const mode of MODES) {
    await page.goto('/');
    await page.getByLabel('Thème').selectOption(mode.theme);
    await page.waitForURL(/\/$/);

    // Les sections sont longues : la capture entière, sinon on ne voit pas le
    // rythme des bandes, qui est tout l'objet de la comparaison.
    await page.screenshot({
      fullPage: true,
      path: join(DIRECTORY, `accueil-375-${mode.name}.png`),
    });
  }
});
