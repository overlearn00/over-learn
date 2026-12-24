import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  enterChildMode,
  signUpAndConfirm,
  switchChild,
  uniqueEmail,
} from './helpers';

/**
 * LE CHOIX DU THÈME : automatique, clair, sombre.
 *
 * Ce que ces parcours vérifient, et pourquoi chacun compte :
 *
 *  1. LE DÉFAUT EST « AUTOMATIQUE », et il se voit à l'absence d'attribut.
 *     C'est ce qui garantit qu'un visiteur qui n'a rien choisi suit toujours
 *     son système, exactement comme avant ce réglage ;
 *  2. LE CHOIX SURVIT AU RECHARGEMENT. Un réglage d'affichage qu'il faut
 *     reposer à chaque page n'est pas un réglage ;
 *  3. AUCUN CLIGNOTEMENT, et c'est le point le plus important. On ne le
 *     vérifie pas à l'oeil — on demande le HTML BRUT au serveur et on
 *     constate que `data-theme` y est déjà. Si l'attribut était posé par du
 *     JavaScript après l'hydratation, il manquerait ici, et la page
 *     s'afficherait une fraction de seconde dans le mauvais mode ;
 *  4. LE CLAIR FORCÉ L'EMPORTE SUR UN SYSTÈME SOMBRE. C'est tout l'objet d'un
 *     choix explicite : `prefers-color-scheme` ne doit plus décider ;
 *  5. LE CHOIX DE L'ENFANT LE SUIT. Il vit avec ses préférences de lecture,
 *     donc il revient quand il reprend la main sur un navigateur qui ne porte
 *     plus son cookie.
 */

/**
 * Le thème attendu sur le document — et une attente, pas une lecture.
 *
 * `toHaveAttribute` RÉESSAIE, et c'est ce qui compte ici : le choix part en
 * formulaire, le serveur répond par une redirection, et l'attribut arrive avec
 * elle. Un `getAttribute` lu dans la foulée du clic constate l'état d'avant.
 *
 * Le piège est le même avec `waitForURL` : la page de départ et la page
 * d'arrivée ont la même adresse, donc l'attente est satisfaite avant que quoi
 * que ce soit ne se passe.
 */
async function expectTheme(page: Page, theme: 'light' | 'dark' | null): Promise<void> {
  const html = page.locator('html');
  if (theme === null) {
    // « Automatique » se lit à l'ABSENCE d'attribut : c'est la media query de
    // tokens.css qui décide, comme avant ce réglage.
    await expect(html).not.toHaveAttribute('data-theme', /.*/);
    return;
  }
  await expect(html).toHaveAttribute('data-theme', theme);
}

/** Ce que le navigateur retient pour dessiner ses propres contrôles. */
async function colorScheme(page: Page): Promise<string> {
  return page.evaluate(() => getComputedStyle(document.documentElement).colorScheme);
}

test('le défaut est automatique, et le choix survit au rechargement', async ({ page }) => {
  // Système en sombre : le défaut doit le suivre SANS poser d'attribut.
  await page.emulateMedia({ colorScheme: 'dark' });
  await page.goto('/');

  await expectTheme(page, null);
  expect(await colorScheme(page)).toBe('dark');

  // Le choix est dans la barre du site, à côté de la langue.
  await page.getByLabel('Thème').selectOption('dark');
  await expectTheme(page, 'dark');

  await page.reload();
  await expectTheme(page, 'dark');

  /*
    ET LE SERVEUR LE REND DÉJÀ : pas de clignotement.

    `page.request` partage le contexte du navigateur, donc le cookie part avec
    la requête. Ce qui revient est le HTML tel qu'il arrive au premier octet,
    avant tout script.
  */
  const html = await (await page.request.get('/')).text();
  expect(html).toContain('data-theme="dark"');

  // Le clair forcé l'emporte sur un système sombre : c'est tout l'objet d'un
  // choix explicite.
  await page.getByLabel('Thème').selectOption('light');
  await expectTheme(page, 'light');
  expect(await colorScheme(page)).toBe('light');

  // Et « Automatique » rend la main au système.
  await page.getByLabel('Thème').selectOption('auto');
  await expectTheme(page, null);
  expect(await colorScheme(page)).toBe('dark');
});

test("le thème de l'enfant est rangé avec son confort de lecture", async ({ page }) => {
  await page.emulateMedia({ colorScheme: 'dark' });
  await signUpAndConfirm(page, uniqueEmail('theme'));
  await acceptConsent(page);
  await createPin(page, '4817');
  await addFirstChild(page, 'Lina', '4e');
  await enterChildMode(page, 'Lina');

  await page.goto('/enfant/reglages');
  await page.getByLabel("Couleurs de l'écran").selectOption('light');
  await expectTheme(page, 'light');

  await page.reload();
  await expectTheme(page, 'light');

  /*
    LE COOKIE EST EFFACÉ, ET LE CHOIX REVIENT QUAND MÊME.

    C'est la seule façon de prouver qu'il est rangé avec l'enfant et non avec
    le navigateur : on enlève le cookie — l'écran repasse donc en automatique,
    donc en sombre — puis on rentre à nouveau en mode enfant, et c'est là que
    les préférences de lecture reposent le clair.
  */
  await page.context().clearCookies({ name: 'ol_theme' });
  await page.reload();
  await expectTheme(page, null);

  // Lina a déjà la main : repasser par « qui joue ? » demande le code.
  await switchChild(page, 'Lina', '4817');
  await expectTheme(page, 'light');
});
