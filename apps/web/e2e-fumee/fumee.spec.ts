import { expect, test, type Page } from '@playwright/test';
import { openParentSpace, signIn } from '../e2e/helpers';

/**
 * LES DEUX GESTES QUI DISENT SI LA BASE ET L'APPLICATION SE PARLENT.
 *
 * Joué contre le site en ligne, après `deploy`. Voir
 * `playwright.fumee.config.ts` pour le pourquoi et les trois garde-fous.
 *
 * Les deux gestes ne sont pas choisis au hasard : ce sont exactement les deux
 * que les lots 1 à 3 ont déplacés en Postgres, et exactement les deux qui
 * étaient cassés en ligne pendant quatre fusions.
 *
 *   1. SUPPRIMER UN PROFIL ENFANT. Le lot 1 a retiré les suppressions
 *      directes et les a remplacées par une fonction qui exige le code
 *      parental. Un web d'avant appelle une fonction qui n'existe plus.
 *   2. ENREGISTRER UNE PRÉFÉRENCE DE LECTURE. Le lot 3 a révoqué l'écriture
 *      directe sur `children.reading_preferences` au profit de
 *      `set_reading_preferences`. Un web d'avant écrit sur une colonne qui le
 *      refuse maintenant.
 *
 * ET LE SECOND EST LE PLUS TRAÎTRE DES DEUX : l'écran de confort de lecture
 * enregistre à chaque changement, sans bouton et SANS ATTENDRE la réponse
 * (`void onSave(next)` dans `components/reading-settings.tsx`). Un refus de la
 * base ne produit donc aucun message : l'enfant déplace le réglage, le voit
 * s'appliquer dans l'aperçu, et le perd au rechargement. C'est invisible, et
 * c'est pour cela qu'on l'automatise ici plutôt que de compter sur un
 * passage à la main.
 *
 * Les quatre helpers importés de `../e2e/helpers` sont ceux qui ne touchent
 * QUE l'interface. On n'importe surtout pas `adminClient` : aucune clé secrète
 * dans ce test.
 */

/** Le contenu de la page, hors barre du site — plusieurs libellés y existent en double. */
const inMain = (page: Page) => page.locator('#contenu');

/**
 * Le préfixe qui dit « ce profil appartient à ce test ».
 *
 * Il sert deux fois : à nommer l'enfant qu'on crée, et à reconnaître ceux
 * qu'une exécution précédente aurait laissés. C'est la seule chose que ce test
 * s'autorise à supprimer.
 */
const PREFIXE = '[QA] fumee';

function identifiants(): { email: string; password: string; pin: string } {
  const email = process.env.FUMEE_PARENT_EMAIL;
  const password = process.env.FUMEE_PARENT_PASSWORD;
  const pin = process.env.FUMEE_PARENT_PIN;

  // Un manque est une ERREUR, jamais un test sauté. Toute la leçon du
  // 2026-12-02 est là : ce qui se saute en silence finit par ne plus jamais
  // tourner, et personne ne s'en aperçoit parce que rien n'est rouge.
  if (!email || !password || !pin) {
    throw new Error(
      'FUMEE_PARENT_EMAIL, FUMEE_PARENT_PASSWORD et FUMEE_PARENT_PIN sont requis. ' +
        'Ce sont les identifiants de la famille de test JETABLE, celle que `docs/brief-recette-manuelle.md` ' +
        'autorise à malmener — jamais un compte réel.',
    );
  }

  return { email, password, pin };
}

/**
 * Un prénom qui dit d'où il vient et quand.
 *
 * Le marqueur `[QA]` est la règle de `docs/brief-recette-manuelle.md` : on ne
 * touche jamais une donnée qu'on n'a pas écrite. L'horodatage évite qu'un
 * reste d'une exécution précédente, laissé par un échec à mi-chemin, soit
 * confondu avec celui de cette exécution.
 */
function prenomDuJour(): string {
  return `${PREFIXE} ${new Date().toISOString().slice(0, 16).replace('T', ' ')}`;
}

/**
 * Supprime le profil nommé EXACTEMENT `prenom`, depuis la liste des enfants.
 *
 * Une seule fonction pour les deux usages — le ménage du début et la
 * suppression qui est le geste testé — parce qu'un ménage qui passerait par un
 * autre chemin que celui qu'on vérifie ne prouverait rien sur ce chemin.
 *
 * `exact: true` n'est pas une précaution de style : par défaut, Playwright
 * cherche le nom accessible en SOUS-CHAÎNE. Un prénom qui serait le début d'un
 * autre viserait alors deux cartes.
 */
async function supprimerLeProfil(page: Page, prenom: string, pin: string): Promise<void> {
  await openParentSpace(page, '/espace-parent/enfants', pin);

  // Le prénom est un titre de niveau 2 dans sa carte, pas un lien : on vise le
  // « Modifier » DE CETTE carte, et non le premier de la liste.
  await page
    .locator('li', { has: page.getByRole('heading', { name: prenom, level: 2, exact: true }) })
    .getByRole('link', { name: 'Modifier' })
    .click();

  await expect(page.getByRole('heading', { name: 'Modifier le profil' })).toBeVisible();
  await expect(
    page.getByRole('heading', { name: `Supprimer le profil de ${prenom} ?`, exact: true }),
  ).toBeVisible();

  await page.getByLabel('Code parental', { exact: true }).fill(pin);
  await page.getByRole('button', { name: 'Oui, supprimer ce profil' }).click();

  // `deleteChildAction` renvoie sur la liste avec `?ok=children.deleted` quand
  // la fonction SQL a répondu « ok », et sur la fiche avec `?e=...` dans tous
  // les autres cas — dont le cas « cette fonction n'existe pas », qui était le
  // défaut en ligne.
  await expect(page.getByRole('status')).toContainText('Profil supprimé.');
  await expect(page).toHaveURL(/\/espace-parent\/enfants\?ok=children\.deleted/);
}

/**
 * LE MÉNAGE D'AVANT, et pourquoi il n'est pas optionnel.
 *
 * Ce test crée un enfant puis le supprime. Une exécution qui s'arrête au
 * milieu — coupure réseau, `deploy` relancé, runner tué — laisse donc le
 * profil derrière elle. Le compte de fumée a une limite de deux profils : au
 * DEUXIÈME reste, le bouton « Ajouter un enfant » disparaît et plus aucune
 * exécution ne peut repartir. L'alarme serait alors cassée en permanence, pour
 * une raison qui n'a rien à voir avec ce qu'elle surveille.
 *
 * On ne supprime QUE ce que ce test a écrit : le prénom doit commencer par
 * `[QA] fumee`. Le reste de la famille de recette ne nous appartient pas,
 * `[QA]` d'une autre provenance compris.
 *
 * La liste est relue à chaque tour : la suppression renvoie sur une page neuve,
 * et les éléments de la précédente ne valent plus rien. La borne de la boucle
 * évite qu'une suppression refusée sans erreur tourne sans fin.
 */
/**
 * Entrer en mode enfant — réécrit ici, et PAS le `enterChildMode` des helpers.
 *
 * Celui-là construit `new RegExp(name)`, ce qui marche pour « Awa » et casse
 * pour nos prénoms : dans une expression régulière, `[QA]` est une classe de
 * caractères qui vaut « Q ou A ». Le motif cherché ne serait plus le prénom.
 * Ici le nom est une CHAÎNE, que Playwright cherche littéralement, en
 * sous-chaîne — le bouton porte aussi le niveau scolaire.
 */
async function entrerEnModeEnfant(page: Page, prenom: string): Promise<void> {
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: prenom }).click();
  await expect(page.getByRole('heading', { name: `Salut ${prenom}` })).toBeVisible();
}

async function supprimerLesRestes(page: Page, pin: string): Promise<void> {
  for (let tour = 0; tour < 6; tour += 1) {
    await openParentSpace(page, '/espace-parent/enfants', pin);

    const titres = (await page.getByRole('heading', { level: 2 }).allTextContents()).map((titre) =>
      titre.trim(),
    );
    const reste = titres.find((titre) => titre.startsWith(PREFIXE));
    if (!reste) return;

    console.log(`Reste d'une exécution précédente, supprimé : ${reste}`);
    await supprimerLeProfil(page, reste, pin);
  }

  throw new Error(
    `Six profils « ${PREFIXE} » d'affilée : la suppression ne fait plus son effet, ou la liste ne se rafraîchit pas.`,
  );
}

test('le site en ligne sait encore supprimer un enfant et enregistrer une préférence de lecture', async ({
  page,
}) => {
  const { email, password, pin } = identifiants();
  const prenom = prenomDuJour();

  await signIn(page, email, password);

  // ------------------------------------------------------------------ ménage
  // AVANT tout le reste : les restes d'une exécution qui s'est arrêtée en
  // chemin. Deux restes suffiraient à bloquer toutes les suivantes.
  await supprimerLesRestes(page, pin);

  // ------------------------------------------------------------------ créer
  // L'enfant de ce test est créé par ce test. On ne supprime jamais un profil
  // qu'on n'a pas écrit : la famille de recette sert aussi à autre chose.
  await openParentSpace(page, '/espace-parent/enfants', pin);

  // Si ce lien manque, le compte est à sa limite de profils APRÈS le ménage :
  // la liste affiche OL002 à sa place. Ce n'est pas le défaut qu'on cherche, et
  // il faut le dire autrement qu'avec « élément introuvable ».
  const ajouter = page.getByRole('link', { name: 'Ajouter un enfant' });
  await expect(
    ajouter,
    'Le compte de fumée est à sa limite de profils enfants, et aucun reste `[QA] fumee` ne ' +
      "l'explique : il faut lui laisser une place libre.",
  ).toBeVisible();

  await ajouter.click();
  await page.getByLabel('Prénom').fill(prenom);
  await page.getByLabel('Niveau scolaire').selectOption('ce2');
  // Portée au contenu : le sélecteur de langue de la barre du haut porte le
  // même libellé que ce bouton.
  await inMain(page).getByRole('button', { name: 'Enregistrer' }).click();

  await expect(page.getByRole('heading', { name: prenom })).toBeVisible();

  // ------------------------------------------------- la préférence de lecture
  // GESTE 2. `set_reading_preferences` est appelée ici, par l'action serveur
  // de `app/enfant/lire/actions.ts`.
  await entrerEnModeEnfant(page, prenom);
  await page.goto('/enfant/reglages');

  const taille = page.locator('#reading-size');
  const police = page.locator('#reading-font');

  // On choisit une valeur DIFFÉRENTE de celle affichée, sinon « rien n'a
  // changé » et « rien n'a été enregistré » se ressemblent trop.
  await expect(taille).toBeVisible();
  const avant = await taille.inputValue();
  const apres = avant === '1.35' ? '1.6' : '1.35';

  // L'écran enregistre sans attendre la réponse (`void onSave`). Recharger
  // tout de suite interromprait l'écriture en vol, et le test accuserait la
  // base d'un refus qu'elle n'a pas prononcé. On attend donc la réponse de
  // l'action serveur AVANT de recharger.
  const ecriture = page.waitForResponse(
    (response) => response.request().method() === 'POST' && response.url().includes('/enfant/'),
  );
  await taille.selectOption(apres);
  const reponse = await ecriture;

  // Un 500 ici EST le défaut qu'on cherche : la fonction SQL a refusé, et
  // l'interface n'en dit rien à l'enfant.
  expect(
    reponse.status(),
    "L'enregistrement du confort de lecture a été refusé par le serveur. " +
      "C'est le symptôme d'un web en ligne plus ancien que la base : il écrit encore " +
      'ce que `set_reading_preferences` est seule à pouvoir écrire.',
  ).toBeLessThan(400);

  await page.goto('/enfant/reglages');
  await expect(
    page.locator('#reading-size'),
    'Le réglage est revenu à sa valeur précédente après rechargement : il a été perdu.',
  ).toHaveValue(apres);

  // La police aussi, parce que c'est un autre champ du même JSONB et que le
  // lot 3 a posé des bornes par champ, pas une borne globale.
  const policeApres = (await police.inputValue()) === 'atkinson' ? 'lexend' : 'atkinson';
  const ecriturePolice = page.waitForResponse(
    (response) => response.request().method() === 'POST' && response.url().includes('/enfant/'),
  );
  await page.locator('#reading-font').selectOption(policeApres);
  await ecriturePolice;

  await page.goto('/enfant/reglages');
  await expect(page.locator('#reading-font')).toHaveValue(policeApres);

  // ---------------------------------------------------------------- supprimer
  // GESTE 1. La suppression passe par le code parental depuis l'ADR 0055, et
  // par une fonction SQL depuis le lot 1. C'est la même fonction que celle du
  // ménage, et c'est voulu : le ménage emprunte le chemin qu'on vérifie.
  await supprimerLeProfil(page, prenom, pin);

  // CE QUI COMPTE : le profil a disparu de la liste. Sans clé secrète, c'est
  // la seule preuve disponible — et c'est celle que le parent voit.
  await expect(page.getByRole('heading', { name: prenom, level: 2, exact: true })).toBeHidden();
});
