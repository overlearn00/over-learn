import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  answerOneCorrectly,
  createPin,
  createTestFamily,
  DEMO_ADMIN,
  DEMO_EDITOR,
  enterChildMode,
  openParentSpace,
  setTestFamilyDays,
  signIn,
  signUpAndConfirm,
  staffSignIn,
  switchChild,
  STRONG_PASSWORD,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * LES SEPT SCÉNARIOS, joués de bout en bout sur le web.
 *
 * POURQUOI CE FICHIER EXISTE alors que chaque morceau est déjà testé
 * ailleurs. Les autres fichiers éprouvent une règle à la fois : le
 * consentement, un badge, le paywall. Celui-ci joue des PARCOURS COMPLETS,
 * dans l'ordre où une vraie famille les vit. Ce n'est pas la même chose : la
 * plupart des défauts trouvés depuis la phase 2 n'étaient pas dans une règle,
 * mais dans l'enchaînement de deux écrans qui marchaient chacun de leur côté.
 *
 * TROIS DES SEPT SE JOUENT DANS LE TEMPS (série de sept jours, essai écoulé,
 * abonnement expiré). Ils passent par les outils de simulation de la phase 4,
 * c'est-à-dire par le MÊME écran qu'Aïda utilisera. Un test qui décalerait
 * l'heure avec la clé secrète prouverait que la base marche, et laisserait
 * l'outil sans vérification.
 */

const inMain = (page: Page) => page.locator('#contenu');

function csv(rows: string[][]): Buffer {
  const body = rows
    .map((line) => line.map((cell) => `"${cell.replaceAll('"', '""')}"`).join(';'))
    .join('\r\n');
  return Buffer.from(`\uFEFF${body}\r\n`, 'utf8');
}

const TEXT_HEADER = ['slug', 'subject_code', 'level_code', 'theme_slug', 'title_fr', 'body_fr'];

// ============================================================== scénario 1
test("scénario 1 — inscription, consentement, profil de l'enfant", async ({ page }) => {
  const email = uniqueEmail('sc1');

  await signUpAndConfirm(page, email);

  // Le consentement vient AVANT tout profil enfant, et la base le refuserait
  // dans l'autre ordre (OL003). L'écran suit donc la règle, il ne la fabrique
  // pas.
  await acceptConsent(page);
  await createPin(page, '1357');
  await addFirstChild(page, 'Maya', 'ce2');

  await expect(page.getByRole('button', { name: /Maya/ })).toBeVisible();

  // Ce qui est réellement enregistré : un prénom, un niveau, un consentement
  // horodaté avec sa version. Rien d'autre sur l'enfant.
  const userId = (await userIdByEmail(email)) as string;
  const admin = adminClient();

  const { data: children } = await admin
    .from('children')
    .select('first_name, level_code')
    .eq('parent_id', userId);

  expect(children).toEqual([{ first_name: 'Maya', level_code: 'ce2' }]);

  const { data: consents } = await admin
    .from('consents')
    .select('terms_version, privacy_version')
    .eq('parent_id', userId);

  expect(consents?.[0]?.terms_version).toBeTruthy();
  expect(consents?.[0]?.privacy_version).toBeTruthy();
});

// ============================================================== scénario 2
test('scénario 2 — avatar, positionnement, premiers exercices, explications', async ({ page }) => {
  const email = uniqueEmail('sc2');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '2468');
  // 4e : le niveau du jeu de démonstration, celui qui porte le test de
  // positionnement en maths et les exercices de français.
  await addFirstChild(page, 'Yanis', '4e');
  await enterChildMode(page, 'Yanis');

  // ------------------------------------------------------------- l'avatar
  await page.goto('/enfant/avatar');
  await page.getByRole('radio', { name: 'Teint 7' }).check();
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();
  await expect(page.getByText('Avatar enregistré')).toBeVisible();

  // Une pièce qui demande un badge est VISIBLE et verrouillée : c'est un
  // objectif, pas une absence.
  await expect(page.getByRole('radio', { name: 'Tresses' })).toBeDisabled();

  // ------------------------------------------------- le positionnement
  // Les exercices de type `positioning` existaient depuis la phase 2a, publiés
  // et injouables : aucun écran ne les proposait. La phase 4 ouvre le test
  // depuis l'entraînement, toutes matières confondues.
  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: 'Test de positionnement' })).toBeVisible();
  await page.getByRole('button', { name: 'Commencer le test' }).click();

  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  await expect(page.getByText('Bien vu !')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
  await expect(page.getByText('10 % de 240 font 24')).toBeVisible();

  // CE QUE LE TEST NE FAIT PAS, et qui est écrit à l'écran : il ne change pas
  // le niveau de l'enfant. La règle qui traduirait un score en niveau suggéré
  // n'est pas tranchée, et l'inventer déplacerait un enfant sur un critère que
  // personne n'a validé.
  await page.getByRole('button', { name: 'Terminer' }).click();
  await expect(page.getByText(/Ton niveau reste celui que ton parent a choisi/)).toBeVisible();

  // ------------------------------------------- premiers exercices, et le
  // moment qui compte : l'explication n'arrive QU'APRÈS que la question soit
  // réglée.
  await page.goto('/enfant/entrainement');
  await page
    .locator('div.ol-card', { hasText: 'Français' })
    .getByRole('button', { name: 'Commencer' })
    .click();

  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await page.getByRole('radio').nth(1).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  await expect(page.getByText('Il te reste 1 essai')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeHidden();

  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();

  await expect(page.getByText('Bien vu !')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Et la progression s'est remplie : les tentatives ont bien été écrites.
  await page.goto('/enfant/progres');
  await expect(page.getByText('Questions répondues')).toBeVisible();
});

// ============================================================== scénario 3
test("scénario 3 — sept jours d'affilée, le badge, la pièce d'avatar", async ({ browser }) => {
  const adminContext = await browser.newContext();
  const adminPage = await adminContext.newPage();
  const familyContext = await browser.newContext();
  const familyPage = await familyContext.newPage();

  const email = uniqueEmail('sc3');
  const name = `Famille série ${Date.now()}`;

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await createTestFamily(adminPage, {
    name,
    email,
    pin: '3690',
    children: [{ firstName: 'Lina', levelCode: '4e' }],
  });

  await signIn(familyPage, email, STRONG_PASSWORD);
  await familyPage.waitForURL(/\/(qui-joue|espace-parent|apres-connexion)/);
  await enterChildMode(familyPage, 'Lina');

  // La médaille est verrouillée, et l'écran dit par quel badge elle s'ouvre.
  await familyPage.goto('/enfant/avatar');
  await expect(familyPage.getByRole('radio', { name: 'Médaille' })).toBeDisabled();

  // SEPT JOURS. Les décalages vont de 0 à 6 : sept dates distinctes, toutes
  // dans l'essai gratuit (sept jours), donc les exercices restent ouverts
  // pendant tout le scénario.
  for (let day = 0; day <= 6; day += 1) {
    if (day > 0) await setTestFamilyDays(adminPage, name, day);
    await answerOneCorrectly(familyPage);
  }

  // Personne n'a rien demandé : la base attribue le badge après la tentative.
  await familyPage.goto('/enfant/badges');
  await expect(familyPage.getByText('Une semaine entière')).toBeVisible();

  // La galerie de badges est une grille de vignettes depuis la revue de la
  // phase D : l'état se lit sur la vignette du badge, pas sur une carte.
  const earned = familyPage
    .locator('.ol-badge-card', { hasText: 'Une semaine entière' })
    .getByText('Gagné', { exact: true });
  await expect(earned).toBeVisible();

  // Et la pièce s'ouvre, puis se porte.
  await familyPage.goto('/enfant/avatar');
  await expect(familyPage.getByRole('radio', { name: 'Médaille' })).toBeEnabled();
  await familyPage.getByRole('radio', { name: 'Médaille' }).check();
  await inMain(familyPage).getByRole('button', { name: 'Enregistrer' }).click();
  await expect(familyPage.getByText('Avatar enregistré')).toBeVisible();

  await adminContext.close();
  await familyContext.close();
});

// ============================================================== scénario 4
/**
 * Abonnement : souscription, renouvellement, résiliation, expiration.
 *
 * CE QUE CE TEST COUVRE ET CE QU'IL NE COUVRE PAS. Il joue le CYCLE DE VIE tel
 * que le produit le voit : les états d'abonnement et, à chaque étape, ce que
 * l'enfant et le parent peuvent faire. Les états sont posés avec la clé
 * secrète, comme un décor qu'un client ne peut pas créer.
 *
 * Il ne passe PAS par Stripe. Le webhook relit systématiquement l'abonnement
 * chez Stripe avant d'écrire — c'est voulu, l'ordre de livraison des
 * événements n'est pas garanti — donc un test sans compte Stripe ne peut pas
 * le traverser. La création du compte Stripe en mode test reste à faire, et
 * c'est écrit dans `TACHES.md`. Les trois parcours du webhook (signature
 * absente, signature forgée, échec en cours de traitement) sont, eux, déjà
 * couverts par `e2e-webhook`.
 */
test('scénario 4 — abonnement : souscription, renouvellement, résiliation, expiration', async ({
  browser,
}) => {
  const adminContext = await browser.newContext();
  const adminPage = await adminContext.newPage();
  const familyContext = await browser.newContext();
  const familyPage = await familyContext.newPage();

  const email = uniqueEmail('sc4');
  const name = `Famille abonnée ${Date.now()}`;

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);
  await createTestFamily(adminPage, {
    name,
    email,
    pin: '4703',
    children: [{ firstName: 'Fanta', levelCode: '4e' }],
  });

  const admin = adminClient();
  const parentId = (await userIdByEmail(email)) as string;

  await signIn(familyPage, email, STRONG_PASSWORD);
  await familyPage.waitForURL(/\/(qui-joue|espace-parent|apres-connexion)/);

  // --------------------------------------------------- l'essai gratuit court
  await enterChildMode(familyPage, 'Fanta');
  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "S'entraîner" })).toBeVisible();

  // ------------------------------------------------------- l'essai s'écoule
  // Dix jours : l'essai gratuit est de sept.
  await setTestFamilyDays(adminPage, name, 10);

  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();

  // Ce qui a été appris RESTE lisible : c'est le comportement « read_only ».
  await familyPage.goto('/enfant/badges');
  await expect(familyPage.getByRole('heading', { name: 'Mes badges' })).toBeVisible();

  // ---------------------------------------------------------- souscription
  // Période payée qui court trente jours DANS L'HEURE DU COMPTE, c'est-à-dire
  // quarante jours après l'heure réelle.
  await admin.from('subscriptions').insert({
    parent_id: parentId,
    status: 'active',
    child_count: 2,
    current_period_end: new Date(Date.now() + 40 * 24 * 3600 * 1000).toISOString(),
  });

  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "S'entraîner" })).toBeVisible();

  await openParentSpace(familyPage, '/espace-parent/abonnement', '4703');
  await expect(familyPage.getByText('Abonnement actif', { exact: true })).toBeVisible();
  await expect(familyPage.getByText('Prochain renouvellement')).toBeVisible();

  // --------------------------------------------------------- renouvellement
  const renewed = new Date(Date.now() + 70 * 24 * 3600 * 1000);
  await admin
    .from('subscriptions')
    .update({ current_period_end: renewed.toISOString() })
    .eq('parent_id', parentId);

  await familyPage.goto('/espace-parent/abonnement');
  await expect(familyPage.getByText('Prochain renouvellement')).toBeVisible();

  // ------------------------------------------------------------ résiliation
  // Résilié, mais la période payée court encore : l'accès RESTE ouvert.
  // Couper un service déjà payé serait du vol, et c'est écrit dans la base.
  await admin
    .from('subscriptions')
    .update({
      status: 'canceled',
      cancel_at: renewed.toISOString(),
      paid_until: renewed.toISOString(),
    })
    .eq('parent_id', parentId);

  await familyPage.goto('/espace-parent/abonnement');
  await expect(familyPage.getByText('Abonnement résilié', { exact: true })).toBeVisible();
  await expect(familyPage.getByText(/Accès ouvert jusqu'au/)).toBeVisible();

  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "S'entraîner" })).toBeVisible();

  // ------------------------------------------------------------- expiration
  // Cent jours : la période payée est dépassée, même dans l'heure du compte.
  await setTestFamilyDays(adminPage, name, 100);

  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "L'abonnement a pris fin" })).toBeVisible();

  // L'administration voit toujours l'enfant de cette famille, abonnement fini compris.
  const card = adminPage.locator('div.ol-card').filter({ hasText: name });
  await card.getByRole('link', { name: /Voir comme Fanta/ }).click();
  await expect(
    adminPage.getByRole('heading', { level: 1, name: /Ce que voit Fanta/ }),
  ).toBeVisible();

  // De retour à l'heure réelle, la période payée court encore : l'accès revient.
  await adminPage.goto('/admin/simulation');
  await card.getByRole('button', { name: "Revenir à l'heure réelle" }).click();
  await expect(adminPage.getByRole('status')).toBeVisible();
  await familyPage.goto('/enfant/entrainement');
  await expect(familyPage.getByRole('heading', { name: "S'entraîner" })).toBeVisible();

  await adminContext.close();
  await familyContext.close();
});

// ============================================================== scénario 5
test("scénario 5 — un second enfant, et l'accès ne change pas", async ({ page }) => {
  const email = uniqueEmail('sc5');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '5912');
  await addFirstChild(page, 'Awa', '4e');

  await enterChildMode(page, 'Awa');
  await answerOneCorrectly(page);

  // Le second enfant est ajouté depuis l'espace parent, derrière le code.
  await openParentSpace(page, '/espace-parent/enfants', '5912');

  await page.getByRole('link', { name: 'Ajouter un enfant' }).click();
  await page.getByLabel('Prénom').fill('Tim');
  await page.getByLabel('Niveau scolaire').selectOption('ce2');
  // Portée au contenu : le sélecteur de langue de la barre du haut porte le
  // même libellé que ce bouton.
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();

  await expect(page.getByRole('heading', { name: 'Tim' })).toBeVisible();

  // CE QUI COMPTE : le premier enfant garde son travail, et le second joue
  // sans que personne n'ait rien payé de plus. L'offre couvre deux enfants.
  await enterChildMode(page, 'Awa');
  await page.goto('/enfant/badges');
  await expect(page.getByText('Gagné', { exact: true }).first()).toBeVisible();

  await switchChild(page, 'Tim', '5912');
  await page.goto('/enfant/entrainement');
  await expect(page.getByRole('heading', { name: "S'entraîner" })).toBeVisible();

  // Et le travail des deux enfants ne se mélange pas : Tim n'a pas de badge.
  await page.goto('/enfant/badges');
  await expect(page.getByText('Gagné', { exact: true })).toBeHidden();
});

// ============================================================== scénario 6
test('scénario 6 — la suppression du compte efface tout', async ({ page }) => {
  const email = uniqueEmail('sc6');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '6124');
  await addFirstChild(page, 'Sira', '4e');

  await enterChildMode(page, 'Sira');
  await answerOneCorrectly(page);

  const userId = (await userIdByEmail(email)) as string;
  const admin = adminClient();

  const { data: childrenBefore } = await admin
    .from('children')
    .select('id')
    .eq('parent_id', userId);
  const childIds = (childrenBefore ?? []).map((row) => row.id);
  expect(childIds).toHaveLength(1);

  const { data: attemptsBefore } = await admin
    .from('attempts')
    .select('id')
    .in('child_id', childIds);
  expect((attemptsBefore ?? []).length).toBeGreaterThan(0);

  await openParentSpace(page, '/espace-parent/reglages', '6124');

  await page.getByLabel('Je comprends que la suppression est définitive').check();
  await page.getByLabel('Pour confirmer, saisissez SUPPRIMER').fill('SUPPRIMER');
  await page.getByLabel('Code parental').fill('6124');
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();

  await expect(page.getByRole('status')).toContainText('Compte supprimé');

  // Plus rien, nulle part — vérifié en contournant la RLS, sans quoi le test
  // ne prouverait rien : un client ne verrait rien de toute façon.
  for (const table of ['parents', 'consents', 'subscriptions'] as const) {
    const { data } = await admin.from(table).select('parent_id:id').eq('id', userId);
    expect(data ?? []).toHaveLength(0);
  }

  const { data: childrenAfter } = await admin.from('children').select('id').eq('parent_id', userId);
  expect(childrenAfter ?? []).toHaveLength(0);

  const { data: attemptsAfter } = await admin
    .from('attempts')
    .select('id')
    .in('child_id', childIds);
  expect(attemptsAfter ?? []).toHaveLength(0);

  expect(await userIdByEmail(email)).toBeNull();
});

// ============================================================== scénario 7
test('scénario 7 — import fautif, corrigé, publié, visible côté enfant', async ({ browser }) => {
  const staffContext = await browser.newContext();
  const staffPage = await staffContext.newPage();
  const familyContext = await browser.newContext();
  const familyPage = await familyContext.newPage();

  await staffSignIn(staffPage, DEMO_EDITOR.email, DEMO_EDITOR.password);

  const stamp = Date.now();
  const slug = `sc7-${stamp}`;
  const titre = `Texte du scénario 7 — ${stamp}`;

  await staffPage.goto('/admin/import');
  const panel = staffPage
    .locator('div.ol-card')
    .filter({ has: staffPage.locator('#fichier-text') });

  // Deux lignes fautives, et deux fautes différentes : un niveau qui n'existe
  // pas, et un titre vide. La seconde est celle qui faisait TOMBER la
  // validation avant la phase 4.
  await panel.locator('input[type="file"]').setInputFiles({
    name: 'textes.csv',
    mimeType: 'text/csv',
    buffer: csv([
      TEXT_HEADER,
      [slug, 'francais', 'cm5', 'vie-quotidienne', titre, 'Un corps importé.'],
      [`${slug}-bis`, 'francais', '4e', 'vie-quotidienne', '', 'Un corps sans titre.'],
    ]),
  });

  await expect(panel.getByText('2 lignes lues : 0 prête, 2 à corriger.')).toBeVisible();
  await expect(panel.getByText(/Ligne 2 —.*cm5/)).toBeVisible();
  await expect(panel.getByText(/Ligne 3 —.*titre/)).toBeVisible();

  // Rien n'a été écrit : un rapport n'est pas un import.
  const admin = adminClient();
  const { data: before } = await admin.from('texts').select('slug').eq('slug', slug);
  expect(before ?? []).toHaveLength(0);

  // Le même fichier, corrigé.
  await panel.locator('input[type="file"]').setInputFiles({
    name: 'textes.csv',
    mimeType: 'text/csv',
    buffer: csv([
      TEXT_HEADER,
      [slug, 'francais', '4e', 'vie-quotidienne', titre, 'Un corps importé.'],
    ]),
  });

  await expect(panel.getByText('1 ligne lue : 1 prête, 0 à corriger.')).toBeVisible();
  await panel.getByRole('button', { name: 'Importer 1 ligne en brouillon' }).click();
  await expect(panel.getByText('1 élément traité, 0 ligne refusée.')).toBeVisible();

  // Publication.
  await staffPage.goto('/admin/textes?statut=draft');
  await staffPage
    .locator('tbody tr', { hasText: titre })
    .getByRole('button', { name: 'Publier', exact: true })
    .click();
  await expect(staffPage.getByText('Statut modifié.')).toBeVisible();

  // Et une vraie famille le voit : c'est la seule preuve que l'import sert à
  // quelque chose.
  const email = uniqueEmail('sc7.famille');
  await signUpAndConfirm(familyPage, email);
  await acceptConsent(familyPage);
  await createPin(familyPage, '7820');
  await addFirstChild(familyPage, 'Imane', '4e');

  await enterChildMode(familyPage, 'Imane');
  await familyPage.goto('/enfant/lire');
  await expect(familyPage.getByRole('heading', { name: titre })).toBeVisible();

  await familyPage.locator('a.ol-resource-card', { hasText: titre }).click();
  await expect(familyPage.getByRole('heading', { level: 1, name: titre })).toBeVisible();
  await expect(familyPage.getByText('Un corps importé.')).toBeVisible();

  await staffContext.close();
  await familyContext.close();
});
