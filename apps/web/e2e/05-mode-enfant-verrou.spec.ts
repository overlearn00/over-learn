import { expect, test, type Page } from '@playwright/test';
import {
  acceptConsent,
  adminClient,
  addFirstChild,
  createPin,
  enterChildMode,
  grantStaffRole,
  signUpAndConfirm,
  staffSignIn,
  STRONG_PASSWORD,
  uniqueEmail,
  unlockWithPin,
} from './helpers';

/**
 * Entrer en mode enfant referme l'espace parent.
 *
 * Le défaut corrigé : la connexion ouvre l'espace parent pour trente minutes,
 * et cette fenêtre survivait au passage en mode enfant. L'enfant n'avait donc
 * aucun code à deviner — il lui suffisait de revenir à « qui joue ? » et de
 * cliquer « espace parent ». C'est exactement le scénario que ce code est
 * censé empêcher, puisque l'enfant joue dans la session de son parent.
 */
test("entrer en mode enfant referme l'espace parent", async ({ page }) => {
  const email = uniqueEmail('verrou-enfant');
  const pin = '7391';

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, pin);
  await addFirstChild(page, 'Keita', 'ce2');

  // À ce stade, l'espace parent est ouvert : le code vient d'être choisi.
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();

  // L'enfant prend la main.
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: /Keita/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Keita' })).toBeVisible();

  // Et le chemin de contournement : retour à « qui joue ? », lien vers
  // l'espace parent. Le code doit être demandé.
  await page.goto('/qui-joue');
  await page.getByRole('link', { name: 'Espace parent' }).click();
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();

  // Le parent, lui, passe avec son code.
  await unlockWithPin(page, pin);
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();
});

test('le mode enfant atteint par son URL referme aussi le verrou', async ({ page }) => {
  const email = uniqueEmail('verrou-url');
  const pin = '8264';

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, pin);
  await addFirstChild(page, 'Awa', '6e');

  // L'espace parent est ouvert : le code vient d'être choisi à la mise en
  // route, et le premier enfant est le profil actif.
  //
  // Ce test se reconnectait ici, pour « rouvrir la fenêtre ». Il ne passait
  // que par une course : `click` rendait la main avant la fin de la connexion,
  // le `goto` suivant l'interrompait, et le profil actif survivait. Une
  // connexion menée à son terme oublie le profil actif — c'est voulu, un
  // nouveau compte ne doit pas hériter de l'enfant du précédent — et `/enfant`
  // renvoie alors à « qui joue ? ». La mise en route suffit.
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();

  // Entrée en mode enfant SANS passer par « qui joue ? » : la page elle-même
  // doit refermer le verrou, sinon le contrôle ne tiendrait qu'à un bouton.
  await page.goto('/enfant');
  await expect(page.getByRole('heading', { name: 'Salut Awa' })).toBeVisible();

  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
});

/**
 * `/enfant/entrer` ne suit pas l'en-tête `x-forwarded-host`.
 *
 * Ces en-têtes sont écrits par celui qui appelle. Tant que la destination en
 * était déduite, une requête forgée faisait répondre à l'application une
 * redirection vers un autre domaine : l'enfant atterrissait sur une copie de
 * l'écran de jeu, et le site d'arrivée recevait l'adresse d'origine. La route
 * lit maintenant `appUrl()`, qui ne dépend d'aucune requête.
 *
 * La requête part d'une session CONNECTÉE : anonyme, elle serait arrêtée par
 * la protection de routes avant même d'atteindre le gestionnaire, et le test
 * ne prouverait rien de la correction.
 */
test("une requête forgée ne détourne pas l'entrée en mode enfant", async ({ page }) => {
  const email = uniqueEmail('forge-host');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '2648');
  await addFirstChild(page, 'Sira', 'ce2');

  const response = await page.request.get('/enfant/entrer', {
    headers: {
      'x-forwarded-host': 'evil.example',
      'x-forwarded-proto': 'https',
    },
    maxRedirects: 0,
  });

  expect(response.status()).toBe(307);

  const destination = response.headers()['location'] ?? '';
  expect(destination).not.toContain('evil.example');
  expect(destination.endsWith('/enfant')).toBe(true);
});

/**
 * L'ADMINISTRATION EST DERRIÈRE LE VERROU PARENTAL, ELLE AUSSI.
 *
 * Le défaut relevé à la revue de la phase D : après « Sortir du mode enfant »,
 * l'écran du code parental s'affichait bien — et taper `/admin` dans la barre
 * d'adresse ouvrait l'administration sans code. La session d'équipe était
 * toujours en aal2, `is_staff()` répondait vrai, et plus rien ne demandait le
 * code. Le verrou protégeait l'espace parent et oubliait la porte la plus
 * sensible du produit : les familles, le contenu, les comptes d'équipe.
 *
 * Ce parcours demande un compte qui soit à la fois une FAMILLE et un membre
 * d'ÉQUIPE : c'est exactement la situation d'Aïda et d'Ibrahima, qui ont leurs
 * propres enfants sur le produit. Les comptes du jeu de démonstration n'ont pas
 * d'enfant, et un compte famille ne peut pas s'attribuer un rôle : le rôle est
 * donc posé avec la clé secrète, comme tout décor qu'un parent ne peut pas
 * créer lui-même.
 */
const ADMIN_PIN = '2846';

/**
 * Un compte famille ET équipe, connecté avec son second facteur, l'enfant
 * « Lina » créé, et l'administration ouverte : l'état de départ à casser.
 */
async function familyStaffAccount(page: Page): Promise<void> {
  const email = uniqueEmail('verrou-admin');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, ADMIN_PIN);
  await addFirstChild(page, 'Lina', 'ce2');

  await grantStaffRole(email, 'admin');

  await staffSignIn(page, email, STRONG_PASSWORD);
  await page.goto('/admin');
  await expect(page.getByRole('heading', { name: 'Administration' })).toBeVisible();
}

/**
 * Simule la fin de la fenêtre de trente minutes du verrou parental, sans
 * attendre trente minutes : le cookie disparaît, comme à son expiration.
 */
async function expireParentUnlock(page: Page): Promise<void> {
  await page.context().clearCookies({ name: 'ol_parent_unlocked' });
}

test("le mode enfant referme aussi l'administration", async ({ page }) => {
  const pin = ADMIN_PIN;
  await familyStaffAccount(page);

  /*
    AU PASSAGE, ET TROUVÉ EN ÉCRIVANT CE TEST : « Qui joue ? » ne liste que les
    enfants de CE compte.

    `children` porte une politique de lecture pour l'équipe (`admin`,
    `support`), nécessaire à l'écran des familles. Un compte qui est à la fois
    une famille et un membre d'équipe la remplit : l'écran listait alors les
    prénoms et les niveaux de TOUS les enfants du produit, et un clic
    l'installait en mode enfant sur le profil d'un inconnu. C'est précisément
    le compte dont ce test a besoin, et c'est celui d'Ibrahima et d'Aïda.
  */
  await page.goto('/qui-joue');
  await expect(page.locator('#contenu ul.ol-list button')).toHaveCount(1);
  await expect(page.getByRole('button', { name: 'Lina · CE2' })).toBeVisible();

  // L'enfant prend la main : le verrou se referme.
  await enterChildMode(page, 'Lina');

  // ET C'EST TOUT LE TEST : l'adresse tapée à la main ne passe plus.
  await page.goto('/admin');
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();

  // Les écrans d'administration profonds sont fermés de la même façon, et
  // l'écran du second facteur aussi — c'est lui qui montre une clé.
  for (const path of ['/admin/familles', '/admin/securite', '/admin/equipe']) {
    await page.goto(path);
    await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();
  }

  // Le parent, lui, passe avec son code, et revient là où il allait.
  await page.goto('/admin');
  await unlockWithPin(page, pin);
  await expect(page.getByRole('heading', { name: 'Administration' })).toBeVisible();
});

/**
 * L'ADMINISTRATION NE SUIT PAS LA FENÊTRE DE TRENTE MINUTES (audit, point 4).
 *
 * La première version fermait `/admin` dès que le verrou parental expirait :
 * un éditeur qui travaillait dans l'administration, sans jamais avoir lancé le
 * mode enfant, était renvoyé au code toutes les demi-heures — et un formulaire
 * envoyé après l'expiration était perdu. La menace est le mode enfant, pas le
 * temps qui passe.
 */
test("l'administration reste ouverte quand la fenêtre du verrou expire sans mode enfant", async ({
  page,
}) => {
  await familyStaffAccount(page);
  await expireParentUnlock(page);

  await page.goto('/admin');
  await expect(page.getByRole('heading', { name: 'Administration' })).toBeVisible();
  await page.goto('/admin/familles');
  await expect(page.getByRole('heading', { name: 'Code parental' })).toHaveCount(0);

  // L'espace parent, lui, garde sa fenêtre : trente minutes passées, le code
  // est redemandé.
  await page.goto('/espace-parent');
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();
});

/**
 * LE TROU QUE LE MARQUEUR DOIT AUSSI FERMER : le parent tape son code, laisse
 * expirer ses trente minutes, et rend le téléphone. L'enfant arrive sur
 * `/enfant` directement, sans repasser par « qui joue ? ». Le marqueur doit
 * être reposé à ce moment-là, sinon l'administration resterait ouverte
 * derrière lui.
 */
test("revenir en mode enfant par l'adresse, après le code, referme l'administration", async ({
  page,
}) => {
  await familyStaffAccount(page);
  await enterChildMode(page, 'Lina');

  await page.goto('/admin');
  await unlockWithPin(page, ADMIN_PIN);
  await expect(page.getByRole('heading', { name: 'Administration' })).toBeVisible();

  await expireParentUnlock(page);
  await page.goto('/enfant');
  await expect(page.getByRole('heading', { name: 'Salut Lina' })).toBeVisible();

  await page.goto('/admin');
  await expect(page.getByRole('heading', { name: 'Code parental' })).toBeVisible();
});

/**
 * MÊME FUITE QUE « QUI JOUE ? », DEUX AUTRES PORTES (audit, point 3).
 *
 * Un compte d'équipe lit tous les enfants par la RLS. Le choix d'un profil et
 * la progression d'un enfant ne vérifiaient l'appartenance QUE par elle : un
 * formulaire forgé installait le mode enfant sur l'enfant d'une autre famille,
 * et une adresse tapée à la main montrait sa progression.
 */
test("un compte famille et équipe n'atteint pas l'enfant d'une autre famille", async ({ page }) => {
  // L'enfant d'une autre famille : « Moussa », du jeu de démonstration.
  const { data: stranger } = await adminClient()
    .from('children')
    .select('id')
    .eq('first_name', 'Moussa')
    .limit(1)
    .single();
  expect(stranger?.id).toBeTruthy();
  const strangerId = String(stranger?.id);

  await familyStaffAccount(page);

  // Le formulaire de « qui joue ? », avec l'identifiant de l'inconnu glissé
  // dans le champ caché : c'est exactement ce qu'enverrait un navigateur
  // modifié.
  await page.goto('/qui-joue');
  await page
    .locator('#contenu input[name="child_id"]')
    .first()
    .evaluate((input, id) => {
      (input as HTMLInputElement).value = id;
    }, strangerId);
  await page.getByRole('button', { name: 'Lina · CE2' }).click();

  await expect(page).toHaveURL(/\/qui-joue\?e=error\.forbidden/);
  await expect(page.getByRole('heading', { name: 'Salut Moussa' })).toHaveCount(0);

  // Et la progression de cet enfant, par son adresse : introuvable.
  const response = await page.goto(`/espace-parent/enfants/${strangerId}/progres`);
  expect(response?.status()).toBe(404);
  await expect(page.getByRole('heading', { name: 'Progression de Moussa' })).toHaveCount(0);
});
