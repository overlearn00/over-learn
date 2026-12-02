import { expect, test, type Page } from '@playwright/test';
import { enterChildMode, openParentSpace, signIn } from '../e2e/helpers';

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
  return `[QA] fumee ${new Date().toISOString().slice(0, 16).replace('T', ' ')}`;
}

test('le site en ligne sait encore supprimer un enfant et enregistrer une préférence de lecture', async ({
  page,
}) => {
  const { email, password, pin } = identifiants();
  const prenom = prenomDuJour();

  await signIn(page, email, password);

  // ------------------------------------------------------------------ créer
  // L'enfant de ce test est créé par ce test. On ne supprime jamais un profil
  // existant : la famille de recette sert aussi à autre chose.
  await openParentSpace(page, '/espace-parent/enfants', pin);

  // Si ce lien manque, le compte est à sa limite de profils : la liste affiche
  // OL002 à sa place. Ce n'est pas le défaut qu'on cherche, et il faut le dire
  // autrement qu'avec « élément introuvable ».
  const ajouter = page.getByRole('link', { name: 'Ajouter un enfant' });
  await expect(
    ajouter,
    'Le compte de fumée est à sa limite de profils enfants : il faut lui laisser une place libre.',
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
  await enterChildMode(page, prenom);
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
  // par une fonction SQL depuis le lot 1.
  await openParentSpace(page, '/espace-parent/enfants', pin);

  // Le prénom est un titre de niveau 2 dans sa carte, pas un lien : on vise le
  // « Modifier » DE CETTE carte, et non le premier de la liste.
  await page
    .locator('li', { has: page.getByRole('heading', { name: prenom, level: 2 }) })
    .getByRole('link', { name: 'Modifier' })
    .click();

  await expect(page.getByRole('heading', { name: 'Modifier le profil' })).toBeVisible();
  await expect(
    page.getByRole('heading', { name: `Supprimer le profil de ${prenom} ?` }),
  ).toBeVisible();

  await page.getByLabel('Code parental', { exact: true }).fill(pin);
  await page.getByRole('button', { name: 'Oui, supprimer ce profil' }).click();

  // CE QUI COMPTE, et c'est la partie que `delete_child` décide seule : le
  // succès, puis l'absence. `deleteChildAction` renvoie sur la liste avec
  // `?ok=children.deleted` quand la fonction a répondu « ok », et sur la fiche
  // avec `?e=...` dans tous les autres cas — dont le cas « cette fonction
  // n'existe pas », qui était le défaut en ligne.
  await expect(page.getByRole('status')).toContainText('Profil supprimé.');
  await expect(page).toHaveURL(/\/espace-parent\/enfants\?ok=children\.deleted/);
  await expect(page.getByRole('heading', { name: prenom, level: 2 })).toBeHidden();
});
