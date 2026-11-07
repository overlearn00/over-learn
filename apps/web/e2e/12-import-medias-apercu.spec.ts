import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  staffSignIn,
  uniqueEmail,
} from './helpers';

/**
 * Phase 3d : second facteur, import en masse, images, aperçu.
 *
 * Ce que ces parcours vérifient, au-delà du fait que « ça marche » :
 *   - un membre d'équipe sans second facteur n'atteint pas l'administration,
 *     et on lui dit quoi faire ;
 *   - un fichier fautif produit un rapport AVANT que rien ne soit écrit, et le
 *     même fichier corrigé crée des brouillons ;
 *   - un brouillon importé se publie et devient visible côté enfant — c'est le
 *     seul test qui prouve que l'import sert à quelque chose ;
 *   - les métadonnées d'une image sont réellement retirées, vérifié sur les
 *     octets déposés et non sur une promesse.
 */

const EDITOR = 'editeur@overlearn.test';
const inMain = (page: Page) => page.locator('#contenu');

function csv(rows: string[][]): Buffer {
  const body = rows
    .map((line) => line.map((cell) => `"${cell.replaceAll('"', '""')}"`).join(';'))
    .join('\r\n');
  // Marque d'ordre des octets, écrite par son code : collée telle quelle,
  // c'est un caractère invisible dans le source, et ESLint le refuse.
  return Buffer.from(`\uFEFF${body}\r\n`, 'utf8');
}

const TEXT_HEADER = ['slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'];

/**
 * Un squelette de JPEG portant un segment APP1 reconnaissable.
 *
 * Pourquoi fabriqué à la main : il faut une chaîne qu'on puisse CHERCHER dans
 * les octets déposés. Avec une vraie photo, l'absence d'EXIF serait difficile à
 * prouver autrement qu'en relisant le code — c'est-à-dire en ne prouvant rien.
 */
const EXIF_MARKER = 'GPS-SECRET-DU-JARDIN';

function jpegWithExif(): Buffer {
  const payload = Buffer.from(`Exif\0\0${EXIF_MARKER}`, 'latin1');
  const app1 = Buffer.concat([
    Buffer.from([0xff, 0xe1]),
    Buffer.from([((payload.length + 2) >> 8) & 0xff, (payload.length + 2) & 0xff]),
    payload,
  ]);

  // SOF0 : précision 8 bits, hauteur 16, largeur 32, un composant.
  const sof0 = Buffer.from([
    0xff, 0xc0, 0x00, 0x0b, 0x08, 0x00, 0x10, 0x00, 0x20, 0x01, 0x01, 0x11, 0x00,
  ]);

  return Buffer.concat([
    Buffer.from([0xff, 0xd8]),
    app1,
    sof0,
    Buffer.from([0xff, 0xda, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3f, 0x00]),
    Buffer.from([0x00, 0x01, 0x02, 0x03]),
    Buffer.from([0xff, 0xd9]),
  ]);
}

test("un membre d'équipe sans second facteur n'entre pas", async ({ page }) => {
  await page.goto('/connexion');
  await page.getByLabel('Adresse électronique').fill(EDITOR);
  await page.getByLabel('Mot de passe', { exact: true }).fill('demo-editeur');
  await page.getByRole('button', { name: 'Se connecter' }).click();
  await page.waitForURL(/\/(espace-parent|apres-connexion|qui-joue|bienvenue)/);

  // Le mot de passe seul : la base refuserait tout, et l'écran l'emmène là où
  // il peut y remédier plutôt que sur une page vide.
  await page.goto('/admin/exercices');
  await expect(page).toHaveURL(/\/admin\/securite/);
  await expect(page.getByRole('heading', { level: 1, name: 'Second facteur' })).toBeVisible();

  // L'écran ne se contente pas de refuser : il dit pourquoi et quoi faire.
  await expect(page.getByText(/Un compte d'équipe donne accès/)).toBeVisible();

  // Et il ne voit rien de l'administration.
  await expect(page.getByRole('heading', { level: 1, name: 'Exercices' })).toBeHidden();
});

test('un fichier fautif donne un rapport, le fichier corrigé crée des brouillons', async ({
  page,
}) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  const stamp = Date.now();
  const bon = `p3d-e2e-bon-${stamp}`;
  const autre = `p3d-e2e-autre-${stamp}`;
  // Titre unique : chaque exécution importe un texte, et un titre réutilisé
  // rendrait le repérage ambigu au deuxième passage.
  const titre = `Un titre importé ${stamp}`;

  await page.goto('/admin/import');

  // Repéré par son champ de fichier et non par son titre : la carte des
  // modèles contient elle aussi le mot « textes ».
  const panel = page.locator('div.ol-card').filter({ has: page.locator('#fichier-text') });

  // Deux lignes, dont une avec un niveau qui n'existe pas.
  await panel.locator('input[type="file"]').setInputFiles({
    name: 'textes.csv',
    mimeType: 'text/csv',
    buffer: csv([
      TEXT_HEADER,
      [bon, 'francais', '4e', 'vie-quotidienne', titre, 'Un corps importé.'],
      [autre, 'francais', 'cm5', 'vie-quotidienne', 'Un autre', 'Un autre corps.'],
    ]),
  });

  await expect(panel.getByText('2 lignes lues : 1 prêtes, 1 à corriger.')).toBeVisible();
  await expect(panel.getByText(/Ligne 3 —.*cm5/)).toBeVisible();

  // Rien n'a été écrit : le bouton d'import n'a pas encore été touché.
  const admin = adminClient();
  const before = await admin.from('texts').select('slug').eq('slug', bon);
  expect(before.data ?? []).toHaveLength(0);

  // Le même fichier, corrigé.
  await panel.locator('input[type="file"]').setInputFiles({
    name: 'textes.csv',
    mimeType: 'text/csv',
    buffer: csv([
      TEXT_HEADER,
      [bon, 'francais', '4e', 'vie-quotidienne', titre, 'Un corps importé.'],
      [autre, 'francais', '4e', 'vie-quotidienne', 'Un autre', 'Un autre corps.'],
    ]),
  });

  await expect(panel.getByText('2 lignes lues : 2 prêtes, 0 à corriger.')).toBeVisible();
  await panel.getByRole('button', { name: 'Importer 2 lignes en brouillon' }).click();
  await expect(panel.getByText('2 éléments créés en brouillon, 0 lignes refusées.')).toBeVisible();

  // En brouillon, et nulle part ailleurs.
  await page.goto('/admin/textes?statut=draft');
  await expect(page.getByRole('heading', { name: titre })).toBeVisible();

  // Publié, il devient visible côté enfant : c'est ce qui prouve que l'import
  // sert à quelque chose.
  await page
    .locator('div.ol-card', { hasText: titre })
    .getByRole('button', { name: 'Publier', exact: true })
    .click();
  await expect(page.getByText('Statut modifié.')).toBeVisible();

  const email = uniqueEmail('import.famille');
  await page.context().clearCookies();
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '7391');
  await addFirstChild(page, 'Imane', '4e');

  await page.getByRole('button', { name: /Imane/ }).click();
  await page.getByRole('link', { name: 'Lire', exact: true }).click();

  // Le titre du texte importé, dans la liste de lecture de son niveau : c'est
  // la seule preuve que l'import sert à quelque chose.
  await expect(page.getByRole('heading', { name: titre })).toBeVisible();

  // Et il s'ouvre.
  await page.locator('div.ol-card', { hasText: titre }).getByRole('link', { name: 'Lire' }).click();
  await expect(page.getByRole('heading', { level: 1, name: titre })).toBeVisible();
  await expect(page.getByText('Un corps importé.')).toBeVisible();
});

test("les métadonnées d'une image sont réellement retirées", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  // Une description unique : chaque exécution ajoute une image, et un titre
  // réutilisé rendrait le repérage ambigu au deuxième passage.
  const alt = `Un plan de lavande sur un balcon ${Date.now()}`;

  await page.goto('/admin/medias');
  await inMain(page).locator('input[type="file"]').setInputFiles({
    name: 'photo du jardin.jpg',
    mimeType: 'image/jpeg',
    buffer: jpegWithExif(),
  });
  await inMain(page).getByLabel("Description de l'image").fill(alt);
  await inMain(page).getByRole('button', { name: "Envoyer l'image" }).click();

  await expect(page.getByText('Image envoyée, en brouillon.')).toBeVisible();
  await expect(page.getByRole('heading', { name: alt })).toBeVisible();

  // Le chemin ne reprend pas le nom d'origine : ni espaces, ni majuscules.
  const admin = adminClient();
  const { data: rows } = await admin
    .from('media')
    .select('path, width, height, byte_size')
    .order('created_at', { ascending: false })
    .limit(1);

  const media = rows?.[0];
  expect(media?.path).toMatch(/^photo-du-jardin-[a-z0-9]{6}\.jpg$/u);

  // Les dimensions ont été lues dans le segment SOF0.
  expect(media?.width).toBe(32);
  expect(media?.height).toBe(16);

  // LA VÉRIFICATION QUI COMPTE : les octets déposés ne contiennent plus la
  // chaîne qui se trouvait dans le segment APP1.
  const { data: file } = await admin.storage.from('media').download(media?.path ?? '');
  const bytes = Buffer.from(await (file as Blob).arrayBuffer());

  expect(bytes.includes(Buffer.from(EXIF_MARKER, 'latin1'))).toBe(false);
  expect(bytes.length).toBeLessThan(jpegWithExif().length);

  // Et l'image reste une image : en-tête et marqueur de fin intacts.
  expect(bytes.subarray(0, 2)).toEqual(Buffer.from([0xff, 0xd8]));
  expect(bytes.subarray(-2)).toEqual(Buffer.from([0xff, 0xd9]));
});

test("l'aperçu suit la saisie et change avec le confort de lecture", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  await page.goto('/admin/exercices/nouveau');
  await expect(page.getByRole('heading', { name: 'Aperçu sur un téléphone' })).toBeVisible();

  const preview = page.locator('div.ol-preview');

  await page.getByLabel('Consigne').fill('Une consigne vue sur un téléphone.');
  await expect(preview.getByText('Une consigne vue sur un téléphone.')).toBeVisible();

  await page.getByLabel('Proposition 1').fill('La première proposition');
  await expect(preview.getByText('La première proposition')).toBeVisible();

  // Une proposition vide n'apparaît pas dans l'aperçu : l'enfant ne la verrait
  // pas non plus.
  await expect(preview.getByText('Proposition 2')).toBeHidden();

  // Le confort de lecture change la taille réellement appliquée.
  const before = await preview.evaluate((node) =>
    getComputedStyle(node).getPropertyValue('--ol-reading-size').trim(),
  );
  await page.getByRole('button', { name: 'Très grand' }).click();
  const after = await preview.evaluate((node) =>
    getComputedStyle(node).getPropertyValue('--ol-reading-size').trim(),
  );

  expect(Number(after)).toBeGreaterThan(Number(before));
});
