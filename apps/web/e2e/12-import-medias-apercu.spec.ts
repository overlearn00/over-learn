import sharp from 'sharp';
import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  confirmAction,
  createPin,
  DEMO_ADMIN,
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
 * Une VRAIE image JPEG, portant des métadonnées reconnaissables.
 *
 * POURQUOI UNE VRAIE IMAGE depuis la phase 4. Le dépôt ne retire plus des
 * segments : il RÉENCODE les pixels avec `sharp`. Un squelette de JPEG
 * fabriqué à la main — en-tête, segment APP1, quatre octets de données — ne se
 * décode pas, et serait donc refusé avec raison. Le test doit éprouver le
 * nettoyage, pas la détection d'un fichier cassé (vérifiée séparément).
 *
 * La chaîne cherchée est écrite dans l'EXIF. Sans elle, l'absence de
 * métadonnées se « prouverait » en relisant le code, c'est-à-dire en ne
 * prouvant rien.
 */
const EXIF_MARKER = 'GPS-SECRET-DU-JARDIN';

async function jpegWithExif(): Promise<Buffer> {
  return await sharp({
    create: { width: 32, height: 16, channels: 3, background: { r: 120, g: 140, b: 90 } },
  })
    .withExif({ IFD0: { Copyright: EXIF_MARKER, Artist: EXIF_MARKER } })
    .jpeg()
    .toBuffer();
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

  await expect(panel.getByText('2 lignes lues : 1 prête, 1 à corriger.')).toBeVisible();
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
  await expect(panel.getByText('2 éléments traités, 0 ligne refusée.')).toBeVisible();

  // En brouillon, et nulle part ailleurs.
  await page.goto('/admin/textes?statut=draft');
  await expect(page.getByRole('rowheader', { name: titre })).toBeVisible();

  // Publié, il devient visible côté enfant : c'est ce qui prouve que l'import
  // sert à quelque chose.
  await page
    .locator('tbody tr', { hasText: titre })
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
  await page.getByRole('link', { name: 'Cours', exact: true }).click();

  // Le titre du texte importé, dans la liste de lecture de son niveau : c'est
  // la seule preuve que l'import sert à quelque chose.
  await expect(page.getByRole('heading', { name: titre })).toBeVisible();

  // Et il s'ouvre.
  await page.locator('a.ol-resource-card', { hasText: titre }).click();
  await expect(page.getByRole('heading', { level: 1, name: titre })).toBeVisible();
  await expect(page.getByText('Un corps importé.')).toBeVisible();
});

test("les métadonnées d'une image sont réellement retirées", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  // Une description unique : chaque exécution ajoute une image, et un titre
  // réutilisé rendrait le repérage ambigu au deuxième passage.
  const alt = `Un plan de lavande sur un balcon ${Date.now()}`;

  const original = await jpegWithExif();

  // Préalable : la chaîne est bien DANS le fichier envoyé. Sans cette
  // vérification, un test qui ne la trouve pas à l'arrivée ne prouverait rien.
  expect(original.includes(Buffer.from(EXIF_MARKER, 'latin1'))).toBe(true);

  await page.goto('/admin/medias');
  await inMain(page).locator('input[type="file"]').setInputFiles({
    name: 'photo du jardin.jpg',
    mimeType: 'image/jpeg',
    buffer: original,
  });
  await inMain(page).getByLabel("Description de l'image").fill(alt);
  await inMain(page).getByRole('button', { name: "Envoyer l'image" }).click();

  await expect(page.getByText('Image envoyée, en brouillon.')).toBeVisible();
  await expect(page.getByRole('rowheader', { name: alt })).toBeVisible();

  // Le chemin ne reprend pas le nom d'origine : ni espaces, ni majuscules.
  const admin = adminClient();
  const { data: rows } = await admin
    .from('media')
    .select('path, width, height, byte_size')
    .order('created_at', { ascending: false })
    .limit(1);

  const media = rows?.[0];
  expect(media?.path).toMatch(/^photo-du-jardin-[a-z0-9]{6}\.jpg$/u);

  // Les dimensions sont celles que le décodeur a lues : le réencodage ne
  // redimensionne pas.
  expect(media?.width).toBe(32);
  expect(media?.height).toBe(16);

  // LA VÉRIFICATION QUI COMPTE : les octets déposés ne contiennent plus la
  // chaîne qui était dans l'EXIF.
  const { data: file } = await admin.storage.from('media').download(media?.path ?? '');
  const bytes = Buffer.from(await (file as Blob).arrayBuffer());

  expect(bytes.includes(Buffer.from(EXIF_MARKER, 'latin1'))).toBe(false);

  // Et plus aucun segment EXIF du tout, pas seulement notre chaîne.
  const reread = await sharp(bytes).metadata();
  expect(reread.exif).toBeUndefined();

  // L'image reste une image, et la même : en-tête, marqueur de fin, format.
  expect(bytes.subarray(0, 2)).toEqual(Buffer.from([0xff, 0xd8]));
  expect(bytes.subarray(-2)).toEqual(Buffer.from([0xff, 0xd9]));
  expect(reread.format).toBe('jpeg');
});

/**
 * Un fichier qui n'est pas une image est refusé par le DÉCODEUR.
 *
 * Avant la phase 4, la décision venait de notre lecture des segments. Elle
 * vient maintenant de `sharp` : ce qui ne se décode pas ne se dépose pas, et
 * on ne promet donc jamais un nettoyage qui n'a pas eu lieu.
 */
test("un fichier qui n'est pas une image n'est pas déposé", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  const admin = adminClient();
  const { count: before } = await admin.from('media').select('id', { count: 'exact', head: true });

  await page.goto('/admin/medias');
  await inMain(page)
    .locator('input[type="file"]')
    .setInputFiles({
      name: 'pas-une-image.jpg',
      mimeType: 'image/jpeg',
      buffer: Buffer.from("Ceci n'est pas une image, c'est une phrase.", 'utf8'),
    });
  await inMain(page).getByLabel("Description de l'image").fill('Un fichier qui ment sur son type');
  await inMain(page).getByRole('button', { name: "Envoyer l'image" }).click();

  await expect(page.getByRole('status')).toContainText("n'a pas la structure d'une image");

  // Et rien n'a été créé : ni fiche, ni fichier orphelin dans le seau.
  const { count: after } = await admin.from('media').select('id', { count: 'exact', head: true });
  expect(after).toBe(before);
});

test("un administrateur confirme avant de supprimer une image, et l'écran la nomme", async ({
  page,
}) => {
  const admin = adminClient();
  const alt = `Une image à supprimer ${Date.now()}`;
  const { data: created, error } = await admin
    .from('media')
    .insert({
      path: `a-supprimer-${Date.now()}.jpg`,
      mime_type: 'image/jpeg',
      byte_size: 10,
      alt: { fr: alt },
    })
    .select('id')
    .single();
  expect(error).toBeNull();

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await page.goto(`/admin/medias?modifier=${created?.id}`);
  await confirmAction(page, "Supprimer l'image", alt);
  await expect(page.getByText('Image supprimée.')).toBeVisible();

  const { data: left } = await admin
    .from('media')
    .select('id')
    .eq('id', created?.id ?? '');
  expect(left).toHaveLength(0);
});

/**
 * UNE CELLULE D'EXPORT NE DOIT PAS ÊTRE UNE FORMULE.
 *
 * Le défaut corrigé en phase 4 : un titre écrit `=HYPERLINK(...)` par
 * quelqu'un qui a accès à l'import ressortait tel quel dans le fichier
 * d'export, et Excel l'EXÉCUTE à l'ouverture — chez Aïda, sur sa machine,
 * hors du navigateur et de toutes ses protections.
 *
 * La correction tient en une apostrophe devant la cellule. Ce test vérifie
 * qu'elle y est, et que la relecture la retire (sans quoi un export réimporté
 * accumulerait des apostrophes).
 */
test("une cellule d'export qui ressemble à une formule est neutralisée", async ({ page }) => {
  await staffSignIn(page, EDITOR, 'demo-editeur');

  const stamp = Date.now();
  const slug = `formule-${stamp}`;
  const titre = `=HYPERLINK("http://exemple.test";"Cliquez")`;

  await page.goto('/admin/import');
  const panel = page.locator('div.ol-card').filter({ has: page.locator('#fichier-text') });

  await panel.locator('input[type="file"]').setInputFiles({
    name: 'textes.csv',
    mimeType: 'text/csv',
    buffer: csv([
      TEXT_HEADER,
      [slug, 'francais', '4e', 'vie-quotidienne', titre, 'Un corps quelconque.'],
    ]),
  });

  await expect(panel.getByText('1 ligne lue : 1 prête, 0 à corriger.')).toBeVisible();
  await panel.getByRole('button', { name: 'Importer 1 ligne en brouillon' }).click();
  await expect(panel.getByText('1 élément traité, 0 ligne refusée.')).toBeVisible();

  // Le titre est enregistré TEL QUEL : on ne mutile pas le contenu de la base.
  // C'est la sortie vers le tableur qui est neutralisée, pas la donnée.
  const admin = adminClient();
  const { data: texts } = await admin.from('texts').select('title').eq('slug', slug);
  expect((texts?.[0]?.title as Record<string, string>).fr).toBe(titre);

  const response = await page.request.get('/admin/export/text');
  expect(response.status()).toBe(200);
  const body = await response.text();

  // L'apostrophe est là, devant le signe égal.
  expect(body).toContain(`'=HYPERLINK`);
  // Et nulle part la formule n'apparaît en tête de cellule.
  expect(body).not.toContain(`;=HYPERLINK`);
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
