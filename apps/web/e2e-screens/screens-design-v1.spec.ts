import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  createPin,
  DEMO_ADMIN,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
  unlockWithPin,
} from '../e2e/helpers';

/**
 * CAPTURES DE LA DESIGN V1 — la charte graphique v2 appliquée.
 *
 * Deux livrables dans ce fichier.
 *
 * 1. TOUS LES ÉCRANS, en 375 px (téléphone) et en 1280 px (ordinateur).
 *
 * 2. LES DEUX ÉCRANS MAQUETTÉS, côte à côte avec la maquette d'Aïda. C'est la
 *    seule preuve qui compte : « ça ressemble » ne se vérifie pas, deux images
 *    alignées oui. La maquette de référence est servie depuis
 *    `docs/sources/design/wireframe-*.html`, avec les polices du dépôt — donc
 *    reproductible hors ligne, et sans appel à un CDN.
 *
 * La comparaison n'est produite QUE dans le projet « mobile » : la maquette
 * d'Aïda est un téléphone de 390 px, et la comparer à un écran de 1 280 px ne
 * dirait rien.
 *
 * Le niveau 4e est celui du jeu de démonstration : c'est là que vivent les
 * exercices publiés, le texte thématique et la leçon.
 */

const ROOT = join(process.cwd(), '..', '..');
const DIRECTORY = join(ROOT, 'docs', 'screens', 'design-v1');
const WIREFRAMES = join(ROOT, 'docs', 'sources', 'design');
const PIN = '4815';
const CHILD = 'Lina';
const LEVEL = '4e';

/** Taille de la maquette d'Aïda : un iPhone 14, en points. */
const WIREFRAME_VIEWPORT = { width: 390, height: 844 };

test('captures de la design v1', async ({ page, browser }, testInfo) => {
  const width = testInfo.project.use.viewport?.width ?? 0;
  const isPhone = width <= 420;
  mkdirSync(DIRECTORY, { recursive: true });

  let index = 0;
  const shoot = async (name: string): Promise<string> => {
    index += 1;
    const file = `${String(index).padStart(2, '0')}-${name}-${width}.png`;
    await page.screenshot({ path: join(DIRECTORY, file), fullPage: true });
    return file;
  };

  /**
   * Capture à la TAILLE DE L'ÉCRAN, et non pleine page.
   *
   * C'est la seule forme comparable à une maquette de téléphone : une capture
   * pleine page déroule le document, et la barre d'onglets — qui est fixée au
   * bas de l'écran — se retrouve au milieu de l'image.
   */
  const shootViewport = async (name: string): Promise<string> => {
    const file = `ecran-${name}-${width}.png`;
    await page.screenshot({ path: join(DIRECTORY, file) });
    return file;
  };

  // ------------------------------------------------- écrans publics
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('accueil-public');

  await page.goto('/connexion');
  await expect(page.getByLabel('Adresse électronique')).toBeVisible();
  await shoot('connexion');

  await page.goto('/inscription');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('inscription');

  await page.goto('/mentions/cgu');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('mentions-cgu');

  // ------------------------------------------------- création du décor
  const email = uniqueEmail('captures-v1');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, PIN);
  await addFirstChild(page, CHILD, LEVEL);

  // ------------------------------------------------- mode enfant
  await page.goto('/qui-joue');
  await shoot('qui-joue');

  await page.getByRole('button', { name: new RegExp(CHILD) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();

  // Un exercice réussi : la série démarre, donc la pastille or apparaît sur
  // l'accueil. Sans cela, la capture ne montrerait pas l'élément le plus
  // caractéristique de la maquette.
  await page.getByRole('link', { name: 'Exercices' }).click();
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();
  await expect(page.getByText('Question 1 sur')).toBeVisible();
  const questionShot = await shoot('exercice-question');
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Bien vu !')).toBeVisible();
  await shoot('exercice-explication');

  // La bibliothèque, puis un texte : ouvrir une ressource alimente la carte
  // « Reprendre une ressource » de l'accueil.
  await page.getByRole('link', { name: 'Cours', exact: true }).click();
  await expect(page.getByRole('heading', { level: 1, name: 'Cours' })).toBeVisible();
  await shoot('cours-bibliotheque');

  const texte = page.locator('a.ol-resource-card').filter({ hasText: 'Texte thématique' }).first();
  await texte.click();
  // Le compteur de pages, et non un titre de niveau 1 : la bibliothèque en a un
  // aussi, et la capture serait alors prise avant la navigation.
  await expect(page.getByText('Page 1 sur')).toBeVisible();
  await shoot('lecture-texte');
  const readingShot = await shootViewport('lecture-texte');

  // La page suivante : c'est la pagination, qui n'existait pas avant.
  await page.getByRole('button', { name: 'Page suivante' }).click();
  await expect(page.getByText('Page 2 sur')).toBeVisible();
  await shoot('lecture-texte-page-2');

  // L'écran de lecture n'a plus de barre d'onglets : la sortie est « Retour ».
  await page.getByRole('link', { name: 'Retour', exact: true }).click();
  const lecon = page.locator('a.ol-resource-card').filter({ hasText: 'Leçon' }).first();
  await lecon.click();
  await expect(page.getByText('Page 1 sur')).toBeVisible();
  await shoot('lecture-lecon');

  // L'accueil, maintenant qu'il a de quoi se remplir : série, exercice du
  // jour, et une ressource à reprendre.
  await page.getByRole('link', { name: 'Retour', exact: true }).click();
  await page.getByRole('link', { name: 'Accueil' }).click();
  await expect(page.getByRole('heading', { name: `Salut ${CHILD}` })).toBeVisible();
  await shoot('accueil-enfant');
  const homeShot = await shootViewport('accueil-enfant');

  await page.getByRole('link', { name: 'Progression' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('progression-enfant');

  await page.goto('/enfant/reglages');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('reglages-enfant');

  await page.goto('/enfant/avatar');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('avatar-enfant');

  await page.goto('/enfant/badges');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('badges-enfant');

  await page.goto('/enfant/aide');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('aide-enfant');

  // ------------------------------------------------- espace parent
  await page.goto('/espace-parent');
  await unlockWithPin(page, PIN);
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('espace-parent');

  await page.goto('/espace-parent/reglages');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('reglages-parent');

  await page.goto('/espace-parent/enfants');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await shoot('enfants-parent');

  // ------------------------------------------------- administration
  // Dans son PROPRE navigateur : un administrateur et un parent ne peuvent pas
  // être connectés en même temps, la connexion du second effacerait le premier.
  const adminContext = await browser.newContext({
    ...(testInfo.project.use.viewport ? { viewport: testInfo.project.use.viewport } : {}),
    locale: testInfo.project.use.locale ?? 'fr-FR',
  });
  const adminPage = await adminContext.newPage();

  const shootAdmin = async (name: string): Promise<void> => {
    index += 1;
    await adminPage.screenshot({
      path: join(DIRECTORY, `${String(index).padStart(2, '0')}-${name}-${width}.png`),
      fullPage: true,
    });
  };

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await adminPage.goto('/admin');
  await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
  await shootAdmin('admin-tableau-de-bord');

  await adminPage.goto('/admin/lecons');
  await expect(adminPage.getByRole('heading', { level: 1, name: 'Leçons' })).toBeVisible();
  await shootAdmin('admin-lecons');

  await adminPage.getByRole('link', { name: 'Modifier' }).first().click();
  await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
  await shootAdmin('admin-lecon-editeur');

  await adminPage.goto('/admin/import');
  await expect(adminPage.getByRole('heading', { level: 1 })).toBeVisible();
  await shootAdmin('admin-import');

  await adminContext.close();

  // ------------------------------------------- aperçu de l'espace professeur
  //
  // Page de chantier, fermée par défaut : elle n'existe que pour montrer que
  // les briques du professeur tiennent sur un téléphone. Rien n'est branché
  // derrière — le tutorat est une fonction de la V2.
  //
  // Capturée à 390 px, la largeur des maquettes d'Aïda, et non à la largeur du
  // projet : c'est la seule façon de comparer à l'identique.
  const tutorContext = await browser.newContext({
    viewport: WIREFRAME_VIEWPORT,
    locale: testInfo.project.use.locale ?? 'fr-FR',
  });
  const tutorPage = await tutorContext.newPage();

  const shootTutor = async (name: string, path: string): Promise<string> => {
    const file = `ecran-${name}-390.png`;
    await tutorPage.goto(path);
    await expect(tutorPage.getByRole('heading', { level: 1 })).toBeVisible();
    await tutorPage.evaluate(() => document.fonts.ready);
    await tutorPage.screenshot({ path: join(DIRECTORY, file) });
    return file;
  };

  await shootTutor('espace-professeur', '/dev/espace-professeur?ecran=accueil');
  const tutorSlotsShot = await shootTutor(
    'mes-disponibilites',
    '/dev/espace-professeur?ecran=disponibilites',
  );

  // Les mêmes écrans en PAGE ENTIÈRE. C'est cette version-là que la
  // comparaison utilise pour l'accueil du professeur : la carte « Remplacement
  // urgent » tombe sous la ligne de flottaison, et la maquette la montre. Une
  // capture d'écran seul laisserait croire qu'elle manque.
  index += 1;
  const tutorHomeShot = `${String(index).padStart(2, '0')}-espace-professeur-390.png`;
  await tutorPage.goto('/dev/espace-professeur?ecran=accueil');
  // La barre d'onglets est FIXÉE au bas de l'écran. Dans une capture pleine
  // page, elle reste donc à la hauteur de l'écran et se retrouve au MILIEU de
  // l'image, par-dessus le contenu. Le temps de la capture, on la rend
  // statique : elle se range à la fin du document, là où la maquette la montre,
  // et plus rien n'est recouvert. Aucune règle de l'application n'est modifiée.
  await tutorPage.addStyleTag({
    content: '.ol-tabbar { position: static !important; }',
  });
  await tutorPage.evaluate(() => document.fonts.ready);
  await tutorPage.screenshot({ path: join(DIRECTORY, tutorHomeShot), fullPage: true });

  index += 1;
  await tutorPage.goto('/dev/espace-professeur?ecran=disponibilites');
  await tutorPage.evaluate(() => document.fonts.ready);
  await tutorPage.screenshot({
    path: join(DIRECTORY, `${String(index).padStart(2, '0')}-mes-disponibilites-390.png`),
    fullPage: true,
  });

  await tutorContext.close();

  // ------------------------------------------------- comparaisons côte à côte
  if (!isPhone) return;

  const comparison = await browser.newContext({ viewport: { width: 1120, height: 1000 } });
  const comparisonPage = await comparison.newPage();

  /** Capture la maquette d'Aïda à sa taille d'origine. */
  const shootWireframe = async (file: string, out: string): Promise<string> => {
    const wireframePage = await comparison.newPage();
    await wireframePage.setViewportSize(WIREFRAME_VIEWPORT);
    await wireframePage.goto(`file://${join(WIREFRAMES, file)}`);
    // Les polices sont déclarées `font-display: block` : attendre leur
    // chargement évite une capture dans la police de repli, qui ferait croire à
    // un écart de typographie.
    await wireframePage.evaluate(() => document.fonts.ready);
    await wireframePage.screenshot({ path: join(DIRECTORY, out) });
    await wireframePage.close();
    return out;
  };

  const pairs = [
    {
      title: 'Accueil élève',
      wireframe: await shootWireframe(
        'wireframe-1-accueil-eleve.html',
        'maquette-accueil-eleve.png',
      ),
      build: homeShot,
      out: 'comparaison-1-accueil-eleve.png',
    },
    {
      title: "Consultation d'une ressource",
      wireframe: await shootWireframe(
        'wireframe-2-consultation-ressource.html',
        'maquette-consultation-ressource.png',
      ),
      build: readingShot,
      out: 'comparaison-2-consultation-ressource.png',
    },
    // Pages 3 et 4 : Aïda ne les a livrées qu'en PDF. Les images de référence
    // sont exportées une fois et versionnées (la commande est dans le README du
    // dossier) : un PDF ne se rend pas dans un navigateur.
    {
      title: 'Espace professeur — accueil',
      wireframe: 'maquette-espace-professeur.png',
      build: tutorHomeShot,
      out: 'comparaison-3-espace-professeur.png',
    },
    {
      title: 'Espace professeur — mes disponibilités',
      wireframe: 'maquette-mes-disponibilites.png',
      build: tutorSlotsShot,
      out: 'comparaison-4-mes-disponibilites.png',
    },
  ];

  for (const pair of pairs) {
    // Page de comparaison construite ici et non gardée dans le dépôt : elle ne
    // sert qu'à aligner deux images, et son contenu dépend du nom des captures.
    const html = `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><style>
  body { margin: 0; padding: 24px; background: #FAF7F2; font: 14px/1.5 system-ui, sans-serif; color: #232049; }
  h1 { font-size: 18px; margin: 0 0 16px; }
  .pair { display: flex; gap: 24px; align-items: flex-start; }
  figure { margin: 0; }
  figcaption { margin-bottom: 8px; font-weight: 600; }
  img { display: block; width: 390px; border: 1px solid rgba(35,32,73,.2); }
</style></head><body>
  <h1>${pair.title} — maquette d'Aïda (gauche) et écran construit (droite), 390 px</h1>
  <div class="pair">
    <figure><figcaption>Maquette</figcaption><img src="${pair.wireframe}" alt=""></figure>
    <figure><figcaption>Construit</figcaption><img src="${pair.build}" alt=""></figure>
  </div>
</body></html>`;

    const file = join(DIRECTORY, pair.out.replace('.png', '.html'));
    writeFileSync(file, html);
    await comparisonPage.goto(`file://${file}`);
    await comparisonPage.evaluate(() => document.fonts.ready);
    await comparisonPage.screenshot({ path: join(DIRECTORY, pair.out), fullPage: true });
  }

  await comparison.close();
});
