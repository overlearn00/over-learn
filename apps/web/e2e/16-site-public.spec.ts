import { expect, test } from '@playwright/test';
import sharp from 'sharp';
import { createAnonClient } from '@over-learn/db';
import { authErrorKey } from '../lib/errors';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  STRONG_PASSWORD,
  uniqueEmail,
} from './helpers';

/**
 * LE SITE PUBLIC : accueil, établissements, démonstration.
 *
 * Ce que ces parcours vérifient, au-delà du fait que les pages s'ouvrent :
 *
 *   - la démonstration marche SANS COMPTE. C'est la porte d'entrée du produit
 *     tant que l'inscription est fermée ; si elle demandait une session, il n'y
 *     aurait plus de porte du tout ;
 *   - la question jouable donne son explication dans les DEUX cas, juste ou
 *     faux. C'est la promesse du produit, et elle est tenue côté navigateur,
 *     sans rien écrire ;
 *   - le réglage `public_signup_open` change ce que le site raconte. Il ne
 *     ferme rien à lui seul — la vraie fermeture est côté Supabase — mais il
 *     doit au moins faire ce qu'il annonce ;
 *   - le site se souvient du VISITEUR CONNECTÉ. Un parent revient sur l'accueil
 *     pour relire les tarifs ou montrer le produit : lui proposer « Connexion »
 *     l'envoie vers un écran qui le redirige aussitôt, et « sans compte, sans
 *     inscription » ne lui dit plus rien. Les deux états sont donc vérifiés,
 *     celui du visiteur comme celui du parent.
 */

/** La bonne reformulation, celle qui dit la même chose que la consigne. */
// Apostrophe DROITE : c'est celle du corpus `ui_strings` (256 droites contre
// deux typographiques). Une apostrophe typographique ici ne trouverait rien.
const CORRECT = /Citez deux idées défendues/;
const WRONG = /Résumez en deux phrases/;

test("l'accueil présente le produit et la question s'essaie", async ({ page }) => {
  await page.goto('/');

  await expect(page.getByRole('heading', { level: 1 })).toContainText("S'entraîner en français");
  await expect(page.getByRole('heading', { name: 'Comment ça marche' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Essayez une question' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Tarifs' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Questions fréquentes' })).toBeVisible();

  // L'accueil de l'élève est MONTRÉ, pas décrit : le cadre porte le vrai
  // balisage de l'écran, avatar compris.
  await expect(page.getByText("L'écran d'accueil d'un élève")).toBeVisible();

  // ÉTAT VISITEUR. L'indice appartient au bouton de démonstration, et la barre
  // propose d'entrer. Le contrôle négatif compte autant que les deux autres :
  // c'est lui qui distingue vraiment les deux états.
  await expect(page.getByText('Sans compte, sans inscription.')).toBeVisible();
  await expect(
    page.locator('.ol-site-header').getByRole('link', { name: 'Connexion' }),
  ).toBeVisible();
  await expect(page.getByRole('button', { name: 'Se déconnecter' })).toHaveCount(0);

  // Mauvaise réponse : l'explication arrive quand même.
  await page.getByRole('radio', { name: WRONG }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Pas tout à fait')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Et on peut recommencer, sans rechargement et sans rien avoir enregistré.
  await page.getByRole('button', { name: 'Réessayer' }).click();
  await page.getByRole('radio', { name: CORRECT }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Bien vu !')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();
});

/**
 * L'ACCUEIL POUR UN PARENT DÉJÀ CONNECTÉ.
 *
 * Le bandeau savait déjà reconnaître une session — il n'y affiche qu'« Espace
 * parent ». La barre et l'indice ne le savaient pas : on proposait à un parent
 * connecté de se connecter, sous une phrase qui vantait l'absence de compte.
 *
 * Le compte est créé PAR L'INTERFACE, et le parcours est mené jusqu'au premier
 * enfant : une base refuse l'espace parent avant le consentement et le code, et
 * un compte laissé à mi-chemin ne serait pas celui qui revient sur l'accueil.
 */
test("un parent connecté retrouve son espace et peut sortir depuis l'accueil", async ({ page }) => {
  await signUpAndConfirm(page, uniqueEmail('parent-accueil'));
  await acceptConsent(page);
  await createPin(page, '5318');
  await addFirstChild(page, 'Sami', 'ce2');

  await page.goto('/');

  // On vise DANS la barre : « Espace parent » est aussi le bouton du bandeau,
  // et le trouver là ne prouverait rien sur la barre.
  const header = page.locator('.ol-site-header');
  await expect(header.getByRole('link', { name: 'Espace parent' })).toBeVisible();
  await expect(header.getByRole('button', { name: 'Se déconnecter' })).toBeVisible();

  // Ce qui a disparu : la porte déjà franchie, et l'argument qui ne s'adresse
  // qu'à quelqu'un sans compte.
  await expect(page.getByRole('link', { name: 'Connexion' })).toHaveCount(0);
  await expect(page.getByText('Sans compte, sans inscription.')).toHaveCount(0);

  // La note de confiance, elle, vaut dans les deux états : elle reste.
  await expect(page.getByText('Hébergé en France.', { exact: false })).toBeVisible();

  // UN SEUL APLAT CORAIL, connecté aussi : c'est « Espace parent » du bandeau.
  const accents = page.locator('.ol-button--accent');
  await expect(accents).toHaveCount(1);
  await expect(accents).toHaveText('Espace parent');

  // La déconnexion marche depuis ici. L'action efface les cookies PUIS redirige
  // vers `/` : l'adresse ne change pas, donc on n'attend pas une URL mais le
  // retour de l'état visiteur — les assertions de Playwright réessaient
  // jusque-là, ce qui tient la transition sans `waitForTimeout`.
  await header.getByRole('button', { name: 'Se déconnecter' }).click();

  await expect(header.getByRole('link', { name: 'Connexion' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Se déconnecter' })).toHaveCount(0);
  await expect(page.getByText('Sans compte, sans inscription.')).toBeVisible();

  // Et la session est bien partie, pas seulement son affichage.
  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/connexion/);
});

test('la page établissements existe et reprend les cinq publics', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('link', { name: 'Voir la page établissements' }).click();

  await expect(page).toHaveURL(/\/etablissements$/);
  await expect(page.getByRole('heading', { level: 1 })).toContainText('établissements');

  for (const audience of [
    'Écoles, collèges, lycées',
    'Conseils régionaux',
    'Missions locales',
    'Universités',
    'Associations et foyers',
  ]) {
    await expect(page.getByRole('heading', { name: audience })).toBeVisible();
  }

  await expect(page.getByRole('heading', { name: 'Travailler ensemble' })).toBeVisible();
});

test('l’image d’accueil choisie se voit sans compte, et elle seule', async ({ page }) => {
  // Le contenu ne se lit plus sans compte (ADR 0096). L'image que l'équipe a
  // posée sur l'accueil est la seule exception : le visiteur doit la voir.
  const service = adminClient();
  const stamp = Date.now();
  const image = await sharp({
    create: { width: 32, height: 16, channels: 3, background: { r: 120, g: 140, b: 90 } },
  })
    .jpeg()
    .toBuffer();
  const paths = [`accueil-${stamp}.jpg`, `reservee-${stamp}.jpg`];
  const ids: string[] = [];

  const setHero = async (value: string): Promise<void> => {
    const { error } = await service
      .from('app_settings')
      .update({ value })
      .eq('key', 'site_hero_media_id');
    expect(error).toBeNull();
  };
  const { data: before } = await service
    .from('app_settings')
    .select('value')
    .eq('key', 'site_hero_media_id')
    .single();

  try {
    for (const path of paths) {
      const upload = await service.storage
        .from('media')
        .upload(path, image, { contentType: 'image/jpeg' });
      expect(upload.error).toBeNull();
      const { data, error } = await service
        .from('media')
        .insert({
          path,
          mime_type: 'image/jpeg',
          byte_size: image.length,
          width: 32,
          height: 16,
          alt: { fr: path },
          status: 'published',
        })
        .select('id')
        .single();
      expect(error).toBeNull();
      ids.push(data!.id as string);
    }

    await setHero(ids[0]!);
    await page.goto('/');
    const shown = page.getByRole('img', { name: paths[0]! });
    await expect(shown).toBeVisible();
    await expect
      .poll(() => shown.evaluate((node) => (node as HTMLImageElement).naturalWidth))
      .toBeGreaterThan(0);

    const visitor = createAnonClient();
    const { data: readable } = await visitor.from('media').select('path').in('path', paths);
    expect(readable).toEqual([{ path: paths[0] }]);
    const reserved = await visitor.storage.from('media').createSignedUrl(paths[1]!, 60);
    expect(reserved.data).toBeNull();
  } finally {
    await setHero(String(before?.value ?? ''));
    await service.from('media').delete().in('id', ids);
    await service.storage.from('media').remove(paths);
  }
});

test('la démonstration s’ouvre sans compte et n’enregistre rien', async ({ page }) => {
  // Aucune connexion avant : c'est tout l'objet du test.
  await page.goto('/demo');

  await expect(page.getByRole('heading', { level: 1, name: 'La démonstration' })).toBeVisible();
  await expect(page.getByText('Démo', { exact: true })).toBeVisible();
  await expect(
    page.getByText("Rien de ce que vous faites ici n'est enregistré.").first(),
  ).toBeVisible();

  // Les trois moments annoncés.
  await expect(page.getByRole('heading', { name: "L'accueil de l'élève" })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Un exercice', exact: true })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Une lecture', exact: true })).toBeVisible();

  // L'exercice se joue, et donne son explication.
  await page.getByRole('radio', { name: CORRECT }).check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByRole('heading', { name: 'Pourquoi' })).toBeVisible();

  // Toujours aucune session : la démonstration n'a pas ouvert de compte.
  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/connexion/);
});

/**
 * LA PAGE DE SUPPRESSION DE COMPTE, celle que Google Play demande.
 *
 * Deux choses comptent : elle s'ouvre SANS session, depuis le pied de page, et
 * son bouton mène vraiment au formulaire de suppression. Le geste lui-même est
 * éprouvé par `04-suppression-du-compte.spec.ts`.
 */
test('la page de suppression de compte s’ouvre sans session', async ({ page }) => {
  await page.goto('/');
  await page.locator('.ol-site-footer').getByRole('link', { name: 'Supprimer mon compte' }).click();

  await expect(page).toHaveURL(/\/suppression-compte$/);
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Supprimer un compte');

  // Google demande que le nom du produit figure sur la page elle-même, et non
  // dans la seule barre du haut.
  await expect(page.getByRole('heading', { level: 1 })).toContainText(/over.learn/i);

  for (const heading of ['Les étapes', 'Ce qui est effacé', 'Ce qui peut rester']) {
    await expect(page.getByRole('heading', { name: heading })).toBeVisible();
  }

  // Les étapes nomment les libellés des réglages : un trou non rempli se
  // verrait ici, pas chez un parent.
  const main = page.locator('#contenu');
  await expect(main).toContainText('SUPPRIMER');
  await expect(main).toContainText('Supprimer définitivement mon compte');
  await expect(main).not.toContainText('{');

  await expect(main.getByRole('link', { name: 'Mot de passe oublié' })).toHaveAttribute(
    'href',
    '/mot-de-passe-oublie',
  );
});

/**
 * L'ADRESSE DE CONTACT vient d'un réglage : posée, elle apparaît aux deux
 * endroits ; vide, il ne reste ni lien mort ni phrase qui invite à écrire.
 */
test('l’adresse de contact suit son réglage, et disparaît quand il est vide', async ({ page }) => {
  const service = adminClient();
  const setEmail = async (value: string): Promise<void> => {
    const { error } = await service
      .from('app_settings')
      .update({ value })
      .eq('key', 'support_email');
    expect(error).toBeNull();
  };

  const { data } = await service
    .from('app_settings')
    .select('value')
    .eq('key', 'support_email')
    .single();
  const original = String(data?.value ?? '');
  const footer = page.locator('.ol-site-footer');
  const main = page.locator('#contenu');

  try {
    await setEmail('aide@overlearn.test');
    await page.goto('/suppression-compte');
    await expect(main.getByRole('link', { name: 'aide@overlearn.test' })).toHaveAttribute(
      'href',
      'mailto:aide@overlearn.test',
    );
    await expect(main).toContainText('jamais votre mot de passe');
    // Ce qui reste d'un abonnement, et combien de temps.
    await expect(main).toContainText('nous les gardons 90 jours');
    await expect(footer.getByRole('link', { name: 'Nous écrire' })).toHaveAttribute(
      'href',
      'mailto:aide@overlearn.test',
    );

    await setEmail('');
    await page.goto('/suppression-compte');
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expect(page.locator('a[href^="mailto:"]')).toHaveCount(0);
    await expect(main).not.toContainText('jamais votre mot de passe');
  } finally {
    await setEmail(original);
  }
});

test('son bouton mène, par la connexion, au formulaire de suppression', async ({ page }) => {
  const email = uniqueEmail('page-suppression');
  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '5318');

  // L'écran suivant prouve que le code est ENREGISTRÉ : effacer les cookies
  // pendant que l'envoi est encore en vol laisserait un compte sans code.
  await expect(page.getByRole('heading', { name: 'Ajouter un premier enfant' })).toBeVisible();

  // Sans session : c'est la situation de quelqu'un qui a désinstallé l'app.
  await page.context().clearCookies();

  await page.goto('/suppression-compte');
  await page.getByRole('link', { name: 'Me connecter pour supprimer' }).click();
  await expect(page).toHaveURL(/\/connexion\?next=/);

  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe', { exact: true }).fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Se connecter' }).click();

  await expect(page).toHaveURL(/\/espace-parent\/reglages$/);
  await expect(page.getByRole('heading', { name: 'Supprimer le compte' })).toBeVisible();
  await expect(
    page.getByRole('button', { name: 'Supprimer définitivement mon compte' }),
  ).toBeVisible();
});

test('inscription fermée : le site le dit, et propose la démonstration', async ({ page }) => {
  const service = adminClient();

  await service.from('app_settings').update({ value: false }).eq('key', 'public_signup_open');

  try {
    await page.goto('/');
    // L'appel à l'action de la barre bascule sur la démonstration.
    await expect(page.getByRole('link', { name: 'Essayer la démo' }).first()).toBeVisible();
    await expect(page.getByRole('link', { name: 'Créer un compte' })).toHaveCount(0);

    // L'écran de connexion ne propose plus une porte close.
    await page.goto('/connexion');
    await expect(
      page.getByRole('link', { name: 'Pas encore de compte ? Essayez la démo' }),
    ).toBeVisible();
    await expect(page.getByRole('link', { name: 'En créer un' })).toHaveCount(0);

    // La page d'inscription existe toujours, et explique.
    await page.goto('/inscription');
    await expect(
      page.getByRole('heading', { name: 'Les inscriptions ne sont pas encore ouvertes' }),
    ).toBeVisible();
    await expect(page.getByLabel('Adresse électronique')).toHaveCount(0);

    /*
     * LE CAS D'AÏDA, de bout en bout.
     *
     * Elle a envoyé le formulaire pendant que l'inscription était fermée côté
     * Supabase. GoTrue répond `signup_disabled`, l'action redirige ici avec la
     * clé traduite, et l'écran doit dire ce qui s'est passé ET par où passer —
     * au lieu de « L'opération n'a pas abouti. Réessayez. », qui invitait à
     * refaire ce qui venait d'échouer.
     */
    await page.goto('/inscription?e=auth.error.signUpClosed');
    await expect(
      page.getByText('Les inscriptions ouvrent bientôt. En attendant, essayez la démo.'),
    ).toBeVisible();
    await page.getByRole('link', { name: 'Essayer la démo' }).first().click();
    await expect(page).toHaveURL(/\/demo$/);
  } finally {
    // Les parcours suivants créent des comptes : on rouvre, quoi qu'il arrive.
    await service.from('app_settings').update({ value: true }).eq('key', 'public_signup_open');
  }
});

/**
 * Le code de refus de GoTrue doit avoir sa traduction.
 *
 * Test unitaire : c'est une table de correspondance, elle n'a besoin ni de
 * navigateur ni de base. Et c'est précisément la ligne qui manquait — un code
 * absent de la table retombe sur le message de repli, qui déguise une décision
 * de produit en panne.
 */
test('un refus d’inscription de GoTrue a son message, pas le repli', () => {
  expect(authErrorKey({ code: 'signup_disabled' } as never)).toBe('auth.error.signUpClosed');
  expect(authErrorKey({ code: 'email_provider_disabled' } as never)).toBe(
    'auth.error.signUpClosed',
  );
  // Témoin : un code inconnu doit, lui, retomber sur le repli.
  expect(authErrorKey({ code: 'quelque_chose_dinconnu' } as never)).toBe('auth.error.generic');
});

/**
 * UNE SEULE COULEUR D'ACCENT PAR ÉCRAN.
 *
 * Règle de la charte v2, et la plus facile à perdre de vue : chaque écran
 * ajoute un bouton, chacun paraît important, et au bout de trois corails plus
 * aucun ne dit « c'est par là ». Le test compte, il ne juge pas — c'est
 * justement ce qu'il faut pour une règle qu'on enfreint par accumulation.
 *
 * Les écrans d'authentification étaient tous en indigo jusqu'à cette revue :
 * l'action qui fait avancer n'y était pas distinguée des autres.
 */
const ACCENT_EXPECTED: { path: string; action: string }[] = [
  { path: '/', action: 'Créer un compte' },
  { path: '/connexion', action: 'Se connecter' },
  { path: '/inscription', action: 'Créer le compte' },
  { path: '/mot-de-passe-oublie', action: 'Envoyer le lien' },
  { path: '/demo', action: 'Créer un compte' },
  { path: '/etablissements', action: 'Essayer la démo' },
  { path: '/suppression-compte', action: 'Me connecter pour supprimer' },
];

for (const { path, action } of ACCENT_EXPECTED) {
  test(`un seul bouton corail sur ${path}, et c'est « ${action} »`, async ({ page }) => {
    await page.goto(path);
    const accents = page.locator('.ol-button--accent');
    await expect(accents).toHaveCount(1);
    await expect(accents).toHaveText(action);
  });
}

/**
 * L'EN-TÊTE REPLIABLE, SUR TÉLÉPHONE.
 *
 * Ce que le test vérifie n'est pas « ça s'ouvre » mais le contrat
 * d'accessibilité : l'état est annoncé avant qu'on appuie (`aria-expanded`),
 * `Échap` referme, et le focus revient sur le bouton. Sans ce retour, le focus
 * retombe au début du document et l'on recommence tout le parcours.
 *
 * Avant cette revue, la barre faisait trois lignes sur 375 px et les quatre
 * rubriques n'y figuraient pas du tout.
 */
test("sur téléphone, l'en-tête tient sur une ligne et son menu se referme", async ({ page }) => {
  await page.setViewportSize({ width: 375, height: 812 });
  await page.goto('/');

  const header = page.locator('.ol-site-header');
  expect((await header.boundingBox())?.height ?? 0).toBeLessThan(96);

  const toggle = page.getByRole('button', { name: 'Navigation du site' });
  await expect(toggle).toHaveAttribute('aria-expanded', 'false');

  // Fermé, le panneau ne laisse échapper aucune de ses entrées.
  await expect(page.getByRole('link', { name: 'Comment ça marche' })).toHaveCount(0);

  await toggle.click();
  await expect(toggle).toHaveAttribute('aria-expanded', 'true');

  // On vise DANS le panneau : « Établissements » existe aussi dans le pied de
  // page, et le trouver là ne prouverait rien sur le menu.
  const panel = page.locator('.ol-site-nav__panel');
  for (const entry of ['Comment ça marche', 'Parents', 'Établissements', 'Tarifs', 'Connexion']) {
    await expect(panel.getByRole('link', { name: entry })).toBeVisible();
  }

  await page.keyboard.press('Escape');
  await expect(toggle).toHaveAttribute('aria-expanded', 'false');
  await expect(toggle).toBeFocused();
});
