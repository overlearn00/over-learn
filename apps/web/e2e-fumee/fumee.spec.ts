import { expect, test, type Locator, type Page } from '@playwright/test';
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

/**
 * ATTENDRE QUE LA CONNEXION AIT ABOUTI. C'est la ligne qui manquait.
 *
 * `signIn` clique sur « Se connecter » et rend la main AUSSITÔT : le helper est
 * partagé avec la suite `e2e`, où plusieurs tests attendent au contraire de
 * rester sur `/connexion` pour y lire un refus. Il ne peut donc pas attendre
 * une destination.
 *
 * Or le geste suivant est un `goto`, et un `goto` ABANDONNE la requête en vol.
 * `signInAction` est posté par `useActionState` : c'est un `fetch`, pas une
 * navigation classique, et rien ne le protège. Si la réponse n'est pas revenue,
 * le cookie de session n'est pas écrit et la page demandée renvoie sur
 * `/connexion` (`requireParent`, `apps/web/lib/session.ts`) — où il n'y a ni
 * titre « Code parental » ni lien « Ajouter un enfant ».
 *
 * C'est l'explication la plus probable des cinq exécutions rouges du
 * 2026-12-09 sur `main`, pas une certitude : la durée observée (28 s) est
 * exactement celle de ce chemin, et le ménage d'avant n'a rien journalisé,
 * ce qu'une page de connexion explique. Ce qui manquait pour trancher — où
 * était la page — est précisément ce que ce fichier ne disait pas. Il le dit
 * maintenant, ici et dans `pourquoiPasDAjout`.
 *
 * On attend donc d'avoir QUITTÉ `/connexion` — c'est la seule chose vraie de
 * toutes les destinations possibles (espace parent, verrou, mise en route).
 * Si la connexion échoue vraiment, le message de la page le dit ici, au lieu
 * de se traduire vingt lignes plus loin en « élément introuvable ».
 */
async function attendreLaConnexion(page: Page): Promise<void> {
  try {
    await page.waitForURL((url) => !url.pathname.startsWith('/connexion'), { timeout: 20_000 });
  } catch {
    // Le refus de connexion vit dans un `ActionStatus` — `role="status"`, pas
    // `role="alert"` (`apps/web/components/ui.tsx`). On lit les deux : une
    // page qu'on ne connaît pas d'avance peut employer l'autre.
    const refus = [
      ...(await page.getByRole('status').allTextContents()),
      ...(await page.getByRole('alert').allTextContents()),
    ]
      .map((texte) => texte.trim())
      .filter(Boolean)
      .join(' ');
    throw new Error(
      `La connexion du compte de fumée n'a pas abouti en vingt secondes (toujours sur ${page.url()}).` +
        (refus ? ` La page dit : « ${refus} »` : " La page n'affiche aucun refus."),
    );
  }
}

/**
 * POURQUOI il n'y a pas de bouton d'ajout — en lisant la page, pas en devinant.
 *
 * L'ancienne version affirmait « le compte est à sa limite de profils » dès que
 * le lien manquait. C'est l'une des explications possibles, et ce n'était pas
 * la bonne : un compte éphémère créé à l'instant n'a aucun profil. Un message
 * d'échec qui affirme une cause qu'il n'a pas vérifiée envoie chercher le
 * défaut à l'endroit où il n'est pas.
 *
 * On lit donc, dans l'ordre : où l'on est, ce que la page annonce comme titre,
 * le compteur de profils, et la présence de l'alerte OL002. La limite n'est
 * nommée que si la page la nomme.
 */
async function pourquoiPasDAjout(page: Page): Promise<string> {
  // CHAQUE LECTURE PORTE SON DÉLAI. Sans lui, `textContent()` sur un élément
  // absent attend le délai du TEST — cent vingt secondes ici —, le test meurt
  // sur un dépassement de temps, et ce message, écrit pour dire ce qui s'est
  // passé, n'est jamais imprimé. Un diagnostic qui peut faire tomber le test
  // qu'il diagnostique ne vaut rien.
  const lire = async (cible: Locator): Promise<string> =>
    (await cible.textContent({ timeout: 2_000 }).catch(() => null))?.trim() ?? '';

  const adresse = page.url();
  const surLaListe = new URL(adresse).pathname === '/espace-parent/enfants';
  const titre = await lire(page.getByRole('heading', { level: 1 }).first());
  const compteur = await lire(
    inMain(page)
      .getByText(/profils? sur \d+ possibles/)
      .first(),
  );
  const limite = await inMain(page)
    .getByText('Vous avez atteint le nombre maximal de profils enfants.')
    .isVisible()
    .catch(() => false);

  // LA LIMITE N'EST NOMMÉE QUE SI LA PAGE LA NOMME. L'ancienne version
  // l'affirmait dès que le lien manquait : c'était une cause parmi plusieurs,
  // présentée comme la seule, et elle a envoyé chercher le défaut là où il
  // n'était pas pendant cinq exécutions.
  if (limite) {
    const profils = (await page.getByRole('heading', { level: 2 }).allTextContents())
      .map((titre2) => titre2.trim())
      .filter(Boolean);
    const restes = profils.filter((nom) => nom.startsWith(PREFIXE));
    return (
      `Le compte est à sa limite de profils enfants (la page affiche OL002, compteur : « ${compteur} »). ` +
      `Profils sur la page : ${profils.length ? profils.join(', ') : 'aucun titre lu'}. ` +
      `Dont ${restes.length} reste(s) « ${PREFIXE} ». ` +
      (restes.length
        ? "Le ménage d'avant ne les a donc pas supprimés."
        : 'Aucun ne vient de ce test : il faut laisser une place libre au compte.')
    );
  }

  if (!surLaListe) {
    return (
      "Le test n'est pas sur la liste des enfants : il n'y a donc pas de lien « Ajouter un " +
      `enfant » à y trouver, et la limite de profils n'est pour rien dans cet échec. ` +
      `Adresse : ${adresse}. Titre de la page : « ${titre} ». ` +
      "Si c'est `/connexion`, la connexion n'a pas tenu ; si c'est `/bienvenue` ou " +
      '`/bienvenue/code`, le compte attend son consentement ou son code parental ; ' +
      "si c'est `/espace-parent/verrou`, le code parental n'a pas été passé."
    );
  }

  return (
    "Sur la liste des enfants, sans lien « Ajouter un enfant » et SANS l'alerte de limite : " +
    'les deux états connus de cette page sont exclus. ' +
    (compteur ? `Compteur de profils : « ${compteur} ».` : "Aucun compteur n'a été lu non plus.") +
    ` Titre de la page : « ${titre} ».`
  );
}

async function supprimerLesRestes(page: Page, pin: string): Promise<void> {
  for (let tour = 0; tour < 6; tour += 1) {
    await openParentSpace(page, '/espace-parent/enfants', pin);

    // ON VÉRIFIE QU'ON EST BIEN SUR LA LISTE avant d'y lire quoi que ce soit.
    // Sans cette ligne, une page de connexion ou de mise en route n'a aucun
    // titre de niveau 2 : le ménage concluait « aucun reste » et rendait la
    // main EN SILENCE, et l'échec tombait vingt lignes plus loin sur un lien
    // introuvable. C'est ce silence qui a fait lire cinq exécutions rouges
    // comme un défaut de l'espace parent.
    if (new URL(page.url()).pathname !== '/espace-parent/enfants') {
      throw new Error(
        `Le ménage d'avant n'a pas atteint la liste des enfants. ${await pourquoiPasDAjout(page)}`,
      );
    }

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
  await attendreLaConnexion(page);

  // ------------------------------------------------------------------ ménage
  // AVANT tout le reste : les restes d'une exécution qui s'est arrêtée en
  // chemin. Deux restes suffiraient à bloquer toutes les suivantes.
  await supprimerLesRestes(page, pin);

  // ------------------------------------------------------------------ créer
  // L'enfant de ce test est créé par ce test. On ne supprime jamais un profil
  // qu'on n'a pas écrit : la famille de recette sert aussi à autre chose.
  await openParentSpace(page, '/espace-parent/enfants', pin);

  const ajouter = page.getByRole('link', { name: 'Ajouter un enfant' });
  const ajoutPossible = await ajouter
    .waitFor({ state: 'visible', timeout: 20_000 })
    .then(() => true)
    .catch(() => false);
  if (!ajoutPossible) throw new Error(await pourquoiPasDAjout(page));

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
