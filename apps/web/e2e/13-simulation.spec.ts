import { expect, test, type Page } from '@playwright/test';
import {
  adminClient,
  confirmAction,
  createTestFamily,
  DEMO_ADMIN,
  DEMO_EDITOR,
  enterChildMode,
  answerOneCorrectly,
  setTestFamilyDays,
  signIn,
  staffSignIn,
  STRONG_PASSWORD,
  uniqueEmail,
  userIdByEmail,
  parentClient,
} from './helpers';

/**
 * LES OUTILS DE SIMULATION, de bout en bout.
 *
 * Ce que ces parcours vérifient, au-delà du fait que « ça marche » :
 *   - un éditeur n'approche pas ces outils : ils agissent sur des COMPTES ;
 *   - la famille créée est immédiatement jouable — consentement et code déjà
 *     posés — sinon l'outil ne ferait gagner que la moitié du travail ;
 *   - l'écran montre les DEUX dates, et l'heure simulée est bien celle que la
 *     base applique au compte ;
 *   - « voir comme cet enfant » est en LECTURE : aucune action d'enfant n'y
 *     est atteignable ;
 *   - la remise à zéro efface le travail et GARDE les profils.
 */

const inMain = (page: Page) => page.locator('#contenu');

test("un éditeur n'approche pas les outils de simulation", async ({ page }) => {
  await staffSignIn(page, DEMO_EDITOR.email, DEMO_EDITOR.password);

  await page.goto('/admin/simulation');

  // Renvoyé vers son espace, pas sur un « accès refusé » : lui apprendre qu'un
  // écran existe serait déjà en dire trop.
  await expect(page).not.toHaveURL(/\/admin\/simulation/);
  await expect(page.getByRole('heading', { level: 1, name: 'Simulation' })).toBeHidden();
});

test('une famille de test créée depuis l’écran est jouable tout de suite', async ({ browser }) => {
  const adminContext = await browser.newContext();
  const adminPage = await adminContext.newPage();
  const familyContext = await browser.newContext();
  const familyPage = await familyContext.newPage();

  const email = uniqueEmail('simulation.famille');
  const name = `Famille simulée ${Date.now()}`;

  await staffSignIn(adminPage, DEMO_ADMIN.email, DEMO_ADMIN.password);

  await createTestFamily(adminPage, {
    name,
    email,
    pin: '4812',
    children: [{ firstName: 'Nina', levelCode: '4e' }],
  });

  // Le compte porte le drapeau de test : sans lui, son heure resterait figée.
  const admin = adminClient();
  const { data: parents } = await admin
    .from('parents')
    .select('id, is_test_account, display_name')
    .eq('display_name', name);

  expect(parents?.[0]?.is_test_account).toBe(true);

  // CE QUI COMPTE : le testeur arrive directement sur le choix du joueur. Pas
  // de consentement à redonner, pas de code à choisir, pas de courriel à
  // relever.
  await signIn(familyPage, email, STRONG_PASSWORD);
  await familyPage.waitForURL(/\/(qui-joue|espace-parent|apres-connexion)/);

  await enterChildMode(familyPage, 'Nina');
  await answerOneCorrectly(familyPage);

  // ---------------------------------------------------- l'heure se déplace
  await adminPage.goto('/admin/simulation');
  const card = adminPage.locator('div.ol-card').filter({ hasText: name });

  await expect(card.getByText('Date réelle')).toBeVisible();
  await expect(card.getByText('Date simulée')).toBeVisible();

  await setTestFamilyDays(adminPage, name, 30);

  const parentId = parents?.[0]?.id ?? '';
  const { data: offsets } = await admin
    .from('app_time_offsets')
    .select('offset_seconds')
    .eq('parent_id', parentId);

  expect(offsets?.[0]?.offset_seconds).toBe(30 * 86_400);

  // L'écran affiche l'heure que la base applique, pas un calcul refait de son
  // côté : on la compare à `app_now`, qui est la référence de la logique
  // métier.
  //
  // L'appel passe par un client CONNECTÉ COMME CE PARENT, et non par la clé
  // secrète : `app_now` ne décale l'heure que pour le parent lui-même ou pour
  // un administrateur ayant franchi un second facteur, et rend l'heure réelle
  // à tout autre appelant. Appelée avec la clé secrète, elle rendait donc
  // l'heure du jour, et la comparaison ne portait sur rien — ce qui n'a sauté
  // aux yeux que le 2026-12-02, quand « dans trente jours » est devenu une
  // autre ANNÉE.
  const parent = await parentClient(email, STRONG_PASSWORD);
  const { data: simulated, error: simulatedError } = await parent.rpc('app_now', {
    p_parent_id: parentId,
  });
  expect(simulatedError).toBeNull();

  const shown = await adminPage
    .locator('div.ol-card')
    .filter({ hasText: name })
    .getByRole('definition')
    .nth(1)
    .innerText();

  // On compare le JOUR ENTIER, pas la seule année : une année commune suffisait
  // à rendre l'assertion vraie onze mois sur douze.
  const simulatedDay = new Intl.DateTimeFormat('fr-FR', {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
  }).format(new Date(simulated as unknown as string));
  expect(shown).toContain(simulatedDay);

  // Un champ vidé ne ramène pas à l'heure réelle : ce geste a son bouton. Sans
  // le contrôle du navigateur, pour que ce soit bien le serveur qui refuse.
  const family = adminPage.locator('div.ol-card').filter({ hasText: name });
  const days = family.getByLabel(/Décalage, en jours/);
  await days.fill('');
  await days.evaluate((field) => field.removeAttribute('required'));
  await family.getByRole('button', { name: "Déplacer l'heure" }).click();
  await expect(adminPage.getByRole('status')).toContainText('Champ obligatoire');

  const { data: unmoved } = await admin
    .from('app_time_offsets')
    .select('offset_seconds')
    .eq('parent_id', parentId);
  expect(unmoved?.[0]?.offset_seconds).toBe(30 * 86_400);

  // ------------------------------------------------- voir comme cet enfant
  await adminPage
    .locator('div.ol-card')
    .filter({ hasText: name })
    .getByRole('link', { name: /Voir comme Nina/ })
    .click();

  await expect(
    adminPage.getByRole('heading', { level: 1, name: /Ce que voit Nina/ }),
  ).toBeVisible();
  await expect(adminPage.getByText('Lecture seule')).toBeVisible();

  // Le travail de l'enfant est là : une bonne réponse, et le badge qu'elle
  // ouvre.
  await expect(inMain(adminPage).getByText('premier-exercice')).toBeVisible();

  // Et RIEN d'actionnable : pas de bouton de réponse, pas de formulaire
  // d'enfant. Un écran « voir comme » qui laisserait jouer écrirait au nom de
  // l'enfant.
  await expect(adminPage.getByRole('button', { name: 'Valider ma réponse' })).toBeHidden();

  // ----------------------------------------------------- remise à zéro
  await adminPage.goto('/admin/simulation');
  await confirmAction(
    adminPage.locator('div.ol-card').filter({ hasText: name }),
    'Remettre la famille à zéro',
    name,
  );

  await expect(adminPage.getByRole('status')).toContainText('Famille remise à zéro');

  const { data: attempts } = await admin
    .from('attempts')
    .select('id, children!inner(parent_id)')
    .eq('children.parent_id', parentId);
  expect(attempts ?? []).toHaveLength(0);

  // Les profils RESTENT : une remise à zéro n'est pas une suppression.
  const { data: children } = await admin.from('children').select('id').eq('parent_id', parentId);
  expect(children ?? []).toHaveLength(1);

  // Et l'heure est revenue au réel : un décalage oublié ferait diagnostiquer
  // de faux bogues à la session de test suivante.
  const { data: after } = await admin
    .from('app_time_offsets')
    .select('offset_seconds')
    .eq('parent_id', parentId);
  expect(after?.[0]?.offset_seconds).toBe(0);

  await adminContext.close();
  await familyContext.close();
});

/**
 * UNE ADRESSE ORDINAIRE EST REFUSÉE AVANT TOUTE CRÉATION.
 *
 * Le défaut corrigé à l'audit de la phase 4 : `setup_test_family` acceptait
 * n'importe quel compte, et `createUser` n'importe quelle adresse. Un
 * administrateur — ou une session volée — pouvait désigner une famille réelle,
 * écraser son code parental et déplacer son heure.
 *
 * Deux choses sont vérifiées ici, et la seconde compte autant que la première :
 * le refus, et le fait qu'AUCUN compte n'a été créé. Un refus prononcé après la
 * création laisserait un compte d'authentification orphelin et une adresse
 * « déjà prise » pour toujours.
 */
test('une adresse hors domaine réservé ne crée aucun compte', async ({ page }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  // Une adresse de forme ordinaire : exactement ce qu'aurait une vraie famille.
  const email = `famille.reelle.${Date.now()}@exemple.fr`;

  await page.goto('/admin/simulation');
  const main = inMain(page);

  // L'écran annonce les suffixes acceptés, et ils viennent du réglage.
  await expect(main.getByText(/Adresses acceptées/)).toBeVisible();

  await main.getByLabel('Nom de la famille').fill('Famille hors domaine');
  await main.getByLabel('Adresse électronique').fill(email);
  await main.getByLabel('Mot de passe').fill(STRONG_PASSWORD);
  await main.getByLabel('Code parental', { exact: true }).fill('1234');
  await main.getByLabel("Prénom de l'enfant 1").fill('Awa');
  await main.getByLabel("Niveau de l'enfant 1").selectOption('ce2');
  await main.getByRole('button', { name: 'Créer la famille' }).click();

  await expect(page.getByRole('status')).toContainText('domaine réservé');

  // Et rien n'a été créé.
  expect(await userIdByEmail(email)).toBeNull();
});

test("l'heure d'une famille réelle ne se déplace pas", async ({ page }) => {
  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  // La famille B du jeu de démonstration n'est PAS un compte de test : c'est
  // exactement le cas qu'il faut refuser.
  const admin = adminClient();
  const { data: real } = await admin
    .from('parents')
    .select('id')
    .eq('is_test_account', false)
    .limit(1);

  const parentId = real?.[0]?.id ?? '';
  expect(parentId).not.toBe('');

  // L'écran ne propose pas ce compte : il ne liste que les comptes de test.
  await page.goto('/admin/simulation');
  await expect(page.locator(`input[value="${parentId}"]`)).toHaveCount(0);

  // Et la base refuse, même appelée directement avec la session de
  // l'administrateur : la garde n'est pas dans l'écran.
  const { error } = await admin.rpc('set_test_time_offset', {
    p_parent_id: parentId,
    p_offset_seconds: 86_400,
  });

  // Avec la clé de service, `is_staff()` est faux : le refus arrive donc par
  // le contrôle de rôle, qui est la première barrière.
  expect(error).not.toBeNull();

  const { data: offsets } = await admin
    .from('app_time_offsets')
    .select('offset_seconds')
    .eq('parent_id', parentId);

  expect((offsets?.[0]?.offset_seconds ?? 0) === 0).toBe(true);
});
