import { createHmac } from 'node:crypto';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import type { Locator, Page } from '@playwright/test';
import { expect } from '@playwright/test';

/**
 * Outils des tests de bout en bout.
 *
 * Deux usages de la clé secrète, et deux seulement :
 *  - PRÉPARER un décor qu'un parent ne peut pas créer lui-même (un deuxième
 *    compte, un compte de test dont on décale l'heure) ;
 *  - VÉRIFIER après coup, en contournant la RLS, qu'une suppression a bien
 *    tout effacé — ce qu'un client soumis à la RLS ne peut pas prouver,
 *    puisqu'il ne verrait rien de toute façon.
 *
 * Elle ne sert jamais à faire, à la place de l'interface, ce que l'interface
 * est censée faire : sinon le test ne testerait plus l'application.
 */

const MAILPIT = 'http://127.0.0.1:54324';

export function adminClient(): SupabaseClient {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) {
    throw new Error(
      'NEXT_PUBLIC_SUPABASE_URL et SUPABASE_SECRET_KEY sont requis. Lancer `supabase start` puis écrire apps/web/.env.local.',
    );
  }
  return createClient(url, key, { auth: { persistSession: false } });
}

/**
 * Un client Supabase CONNECTÉ COMME CE PARENT, et non avec la clé secrète.
 *
 * Pourquoi ce deuxième client existe : `app_now(p_parent_id)` ne rend l'heure
 * décalée qu'à l'appelant qui EST ce parent, ou à un administrateur
 * (`20261106120100_app_now_caller_check.sql`). Elle rend l'heure RÉELLE à tout
 * autre appelant, sans un mot d'erreur — un test qui compare l'écran à cette
 * valeur ne compare donc rien.
 *
 * Deux appelants sont exclus, pour deux raisons différentes :
 *  - la CLÉ SECRÈTE : `auth.uid()` y est nul, et `is_staff()` y est faux ;
 *  - un membre du staff connecté par MOT DE PASSE SEUL : depuis
 *    `20261107150000_staff_mfa.sql`, `is_staff()` exige `aal2`, et un mot de
 *    passe s'arrête à `aal1`. Monter un second facteur pour lire une heure
 *    serait beaucoup de décor pour une seule assertion.
 *
 * Le parent, lui, passe par la première branche de la fonction, qui ne demande
 * aucun second facteur. Ce client ne sert qu'à LIRE.
 */
export async function parentClient(email: string, password: string): Promise<SupabaseClient> {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) {
    throw new Error(
      'NEXT_PUBLIC_SUPABASE_URL et NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY sont requis.',
    );
  }

  const client = createClient(url, key, { auth: { persistSession: false } });
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) throw error;
  return client;
}

export function uniqueEmail(prefix: string): string {
  return `${prefix}.${Date.now()}.${Math.floor(Math.random() * 1e6)}@overlearn.test`;
}

export const STRONG_PASSWORD = 'mot-de-passe-de-test-1';

/** Un courriel reçu par la boîte de test locale (Mailpit), le plus récent d'abord. */
interface MailpitMessage {
  ID: string;
  To: { Address: string }[];
}

async function fetchJson<T>(url: string): Promise<T> {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${url} a répondu ${response.status}`);
  return (await response.json()) as T;
}

/**
 * Lien de confirmation ou de réinitialisation reçu par une adresse.
 *
 * On lit la boîte de test plutôt que de confirmer le compte avec la clé
 * secrète : le but est justement de vérifier que le courriel part et que son
 * lien fonctionne.
 */
export async function waitForEmailLink(email: string, timeoutMs = 20_000): Promise<string> {
  const deadline = Date.now() + timeoutMs;

  while (Date.now() < deadline) {
    const { messages } = await fetchJson<{ messages: MailpitMessage[] }>(
      `${MAILPIT}/api/v1/messages?limit=50`,
    );
    const found = messages.find((message) =>
      message.To.some((recipient) => recipient.Address.toLowerCase() === email.toLowerCase()),
    );

    if (found) {
      const body = await fetchJson<{ Text: string; HTML: string }>(
        `${MAILPIT}/api/v1/message/${found.ID}`,
      );
      const source = `${body.Text}\n${body.HTML}`;
      const match = source.match(/https?:\/\/[^\s"'<>]+/);
      if (match) return match[0].replaceAll('&amp;', '&');
    }

    await new Promise((resolve) => setTimeout(resolve, 500));
  }

  throw new Error(`Aucun courriel reçu pour ${email} en ${timeoutMs} ms.`);
}

/** Inscription complète : formulaire, courriel, lien cliqué. */
export async function signUpAndConfirm(page: Page, email: string): Promise<void> {
  await page.goto('/inscription');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe').fill(STRONG_PASSWORD);
  await page.getByRole('button', { name: 'Créer le compte' }).click();

  await expect(page.getByRole('heading', { name: 'Vérifiez votre boîte' })).toBeVisible();

  const link = await waitForEmailLink(email);
  await page.goto(link);
}

export async function signIn(page: Page, email: string, password = STRONG_PASSWORD): Promise<void> {
  await page.goto('/connexion');
  await page.getByLabel('Adresse électronique').fill(email);
  await page.getByLabel('Mot de passe', { exact: true }).fill(password);
  await page.getByRole('button', { name: 'Se connecter' }).click();
}

/** Consentement : les deux cases, puis on continue. */
export async function acceptConsent(page: Page): Promise<void> {
  await expect(page.getByRole('heading', { name: 'Avant de commencer' })).toBeVisible();
  await page.getByLabel("J'accepte les conditions générales d'utilisation").check();
  await page
    .getByLabel(
      "J'ai lu la politique de confidentialité et je consens au traitement des données de mon enfant",
    )
    .check();
  await page.getByRole('button', { name: "J'accepte et je continue" }).click();
}

export async function createPin(page: Page, pin: string): Promise<void> {
  await expect(page.getByRole('heading', { name: 'Choisir le code parental' })).toBeVisible();
  await page.getByLabel('Code parental', { exact: true }).fill(pin);
  await page.getByLabel('Confirmer le code').fill(pin);
  await page.getByRole('button', { name: 'Enregistrer le code' }).click();
}

/** `levelCode` est le code du référentiel (cp, 6e, 2nde…), pas son libellé. */
export async function addFirstChild(
  page: Page,
  firstName: string,
  levelCode: string,
): Promise<void> {
  await expect(page.getByRole('heading', { name: 'Ajouter un premier enfant' })).toBeVisible();
  await page.getByLabel('Prénom').fill(firstName);
  await page.getByLabel('Niveau scolaire').selectOption(levelCode);
  await page.getByRole('button', { name: 'Continuer' }).click();

  // `click` rend la main dès que le clic est posé, pas quand la redirection
  // est arrivée. Sans cette attente, la suite du test interroge la base
  // pendant que l'écriture est encore en vol — et ne trouve rien.
  await page.waitForURL(/\/qui-joue/);
}

export async function unlockWithPin(page: Page, pin: string): Promise<void> {
  await page.getByLabel('Code parental', { exact: true }).fill(pin);
  await page.getByRole('button', { name: 'Valider' }).click();
}

/** Identifiant du compte, par son adresse : pour les vérifications en base. */
export async function userIdByEmail(email: string): Promise<string | null> {
  const admin = adminClient();
  const wanted = email.toLowerCase();

  // L'API d'administration pagine, et chaque exécution des tests ajoute des
  // comptes : ne chercher que dans la première page revient à ne plus trouver
  // le compte du jour au bout de quelques dizaines d'exécutions.
  for (let page = 1; page <= 50; page += 1) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 200 });
    if (error) throw error;
    if (data.users.length === 0) return null;

    const user = data.users.find((candidate) => candidate.email?.toLowerCase() === wanted);
    if (user) return user.id;
  }

  return null;
}

/**
 * Donne un rôle d'équipe à un compte existant, avec la clé secrète.
 *
 * Usage conforme à la règle de ce fichier : PRÉPARER un décor qu'un parent ne
 * peut pas créer lui-même. Un rôle d'équipe ne s'auto-attribue pas — c'est
 * tout l'objet de `staff_members` et de sa RLS — et les comptes du jeu de
 * démonstration ne sont pas des familles : il en faut un qui soit les deux à
 * la fois pour éprouver le verrou parental devant l'administration.
 */
export async function grantStaffRole(email: string, role: 'admin' | 'editor'): Promise<void> {
  const userId = await userIdByEmail(email);
  if (!userId) throw new Error(`Compte introuvable : ${email}`);

  const admin = adminClient();
  const { error } = await admin
    .from('staff_members')
    .upsert({ user_id: userId, role }, { onConflict: 'user_id' });

  if (error) throw error;
}

// =========================================================== second facteur
/**
 * CODE TOTP, calculé ici.
 *
 * Pourquoi pas une bibliothèque : l'algorithme tient en vingt lignes
 * (RFC 6238), et ajouter une dépendance aux tests pour cela serait démesuré.
 * Le calcul sert UNIQUEMENT aux tests : la clé est celle que l'écran
 * d'inscription vient d'afficher, sur une base locale jetable.
 */
function base32Decode(input: string): Buffer {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const clean = input.toUpperCase().replaceAll(/[^A-Z2-7]/gu, '');

  let bits = 0;
  let value = 0;
  const out: number[] = [];

  for (const char of clean) {
    value = (value << 5) | alphabet.indexOf(char);
    bits += 5;
    if (bits >= 8) {
      out.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }

  return Buffer.from(out);
}

export function totpCode(secret: string, atMs = Date.now()): string {
  const counter = Math.floor(atMs / 1000 / 30);

  const buffer = Buffer.alloc(8);
  buffer.writeUInt32BE(Math.floor(counter / 2 ** 32), 0);
  buffer.writeUInt32BE(counter % 2 ** 32, 4);

  const digest = createHmac('sha1', base32Decode(secret)).update(buffer).digest();
  const offset = (digest[digest.length - 1] as number) & 0x0f;

  const binary =
    (((digest[offset] as number) & 0x7f) << 24) |
    ((digest[offset + 1] as number) << 16) |
    ((digest[offset + 2] as number) << 8) |
    (digest[offset + 3] as number);

  return String(binary % 1_000_000).padStart(6, '0');
}

/**
 * Les clés inscrites pendant cette exécution, par adresse.
 *
 * Un facteur n'affiche sa clé QU'UNE FOIS, à l'inscription. Le premier test
 * qui touche un compte d'équipe l'inscrit et garde la clé ici ; les suivants
 * se contentent de présenter un code. Playwright tourne avec un seul worker
 * dans ce projet, donc une variable de module suffit — et c'est exactement la
 * situation d'un vrai membre d'équipe, qui inscrit une fois et vérifie ensuite.
 */
const STAFF_SECRETS = new Map<string, string>();

/**
 * Connexion d'un membre de l'équipe, second facteur compris.
 *
 * Depuis la phase 3d, `is_staff()` exige `aal2` : sans ce passage, un éditeur
 * ne verrait aucun brouillon et n'écrirait rien. Ce n'est donc pas un détour
 * de test, c'est le parcours réel.
 */
export async function staffSignIn(page: Page, email: string, password: string): Promise<void> {
  await signIn(page, email, password);
  await page.waitForURL(/\/(espace-parent|apres-connexion|qui-joue|bienvenue)/);

  await page.goto('/admin');

  // Déjà en aal2 (cas qui n'arrive pas avec un navigateur neuf, mais le test
  // ne doit pas en dépendre).
  if (!page.url().includes('/admin/securite')) return;

  const known = STAFF_SECRETS.get(email);

  if (known) {
    await submitCode(page, known, 'Vérifier');
    return;
  }

  // Aucune clé connue de CETTE exécution. Un facteur peut pourtant exister en
  // base, laissé par une exécution précédente : l'écran proposerait alors
  // d'entrer un code dont nous n'avons pas la clé, et le test attendrait un
  // lien qui n'est pas là. On repart donc d'une base propre pour ce compte.
  //
  // Un facteur ne montre sa clé qu'à l'inscription : c'est vrai aussi pour un
  // vrai membre d'équipe, qui n'a pas d'autre recours que d'en inscrire un
  // nouveau s'il a perdu le premier.
  await clearMfaFactors(email);

  STAFF_SECRETS.set(email, await enrollSecondFactor(page));
}

/** Inscrit un second facteur depuis l'écran, et rend la clé qu'il a montrée. */
export async function enrollSecondFactor(page: Page): Promise<string> {
  await page.goto('/admin/securite?nouveau=1');
  const secret = (await page.locator('p.ol-reading').first().innerText()).trim();
  await submitCode(page, secret, "Confirmer l'inscription");
  return secret;
}

/**
 * Entre un code, en évitant la fin de fenêtre.
 *
 * Un code calculé à la vingt-neuvième seconde d'un pas de trente peut être
 * périmé au moment où le serveur le lit. Plutôt qu'un test qui échoue une fois
 * sur trente, on attend le pas suivant.
 */
export async function submitCode(
  page: Page,
  secret: string,
  button: string,
  arrival = /\/admin(\?|$)/,
): Promise<void> {
  const remaining = 30 - (Math.floor(Date.now() / 1000) % 30);
  if (remaining < 3) {
    await new Promise((resolve) => setTimeout(resolve, remaining * 1000 + 500));
  }

  await page.getByLabel('Code à six chiffres').fill(totpCode(secret));
  await page.getByRole('button', { name: button }).click();
  await page.waitForURL(arrival);
}

/**
 * Retire tous les facteurs d'un compte, avec la clé secrète.
 *
 * Usage de la clé conforme à la règle du fichier : PRÉPARER un décor qu'un
 * client ne peut pas créer lui-même. Ici, remettre un compte de démonstration
 * dans l'état « aucun second facteur » entre deux exécutions.
 */
async function clearMfaFactors(email: string): Promise<void> {
  const userId = await userIdByEmail(email);
  if (!userId) return;

  const admin = adminClient();
  const { data } = await admin.auth.admin.mfa.listFactors({ userId });

  for (const factor of data?.factors ?? []) {
    await admin.auth.admin.mfa.deleteFactor({ userId, id: factor.id });
  }
}

// ============================================================ simulation
/**
 * Les comptes d'équipe du jeu de démonstration.
 *
 * Écrits ici et non dans chaque fichier : ils viennent de `supabase/seed.sql`,
 * et une adresse recopiée à cinq endroits finit par diverger de la sixième.
 */
export const DEMO_ADMIN = { email: 'admin@overlearn.test', password: 'demo-admin' };
export const DEMO_EDITOR = { email: 'editeur@overlearn.test', password: 'demo-editeur' };

export interface TestFamilySpec {
  name: string;
  email: string;
  pin: string;
  children: { firstName: string; levelCode: string }[];
}

/**
 * Crée une famille de test DEPUIS L'ÉCRAN d'administration.
 *
 * Pourquoi par l'écran et non par la clé secrète : c'est justement l'outil
 * qu'on vient éprouver. Une famille posée en base par le test prouverait que la
 * base marche, et laisserait l'écran — celui qu'Aïda utilisera — sans aucune
 * vérification.
 *
 * `adminPage` doit déjà être connectée en administrateur, second facteur
 * compris.
 */
export async function createTestFamily(adminPage: Page, spec: TestFamilySpec): Promise<void> {
  await adminPage.goto('/admin/simulation');

  const main = adminPage.locator('#contenu');

  await main.getByLabel('Nom de la famille').fill(spec.name);
  await main.getByLabel('Adresse électronique').fill(spec.email);
  await main.getByLabel('Mot de passe').fill(STRONG_PASSWORD);
  await main.getByLabel('Code parental', { exact: true }).fill(spec.pin);

  for (const [index, child] of spec.children.entries()) {
    await main.getByLabel(`Prénom de l'enfant ${index + 1}`).fill(child.firstName);
    await main.getByLabel(`Niveau de l'enfant ${index + 1}`).selectOption(child.levelCode);
  }

  await main.getByRole('button', { name: 'Créer la famille' }).click();
  await expect(adminPage.getByRole('status')).toContainText('Famille de test créée');
}

/**
 * Déplace l'heure d'une famille de test, en jours, depuis l'écran.
 *
 * La valeur est ABSOLUE : `7` place le compte sept jours après l'heure réelle,
 * quel que soit le décalage en place. C'est la règle de la fonction en base, et
 * le test en dépend — une série de sept jours obtenue par additions
 * successives ne serait pas le même scénario.
 */
export async function setTestFamilyDays(
  adminPage: Page,
  familyName: string,
  days: number,
): Promise<void> {
  await adminPage.goto('/admin/simulation');

  const card = adminPage.locator('div.ol-card').filter({ hasText: familyName });

  await card.getByLabel(/Décalage, en jours/).fill(String(days));
  await card.getByRole('button', { name: "Déplacer l'heure" }).click();
  await expect(adminPage.getByRole('status')).toContainText('Heure du compte déplacée');
}

/**
 * Un geste sans retour, en deux temps : le bouton rouge ouvre, le panneau nomme ce
 * qui est visé, et le bouton du panneau agit (`ConfirmAction`).
 */
export async function confirmAction(scope: Page | Locator, label: string, target: string) {
  const confirmation = scope.locator('details.ol-confirm', { hasText: label });
  const act = confirmation.getByRole('button', { name: label });

  await expect(act).toBeHidden();
  await confirmation.locator('summary').click();
  await expect(confirmation.getByText(target, { exact: true })).toBeVisible();
  await act.click();
}

/** Entre dans le mode enfant depuis « qui joue ? ». */
export async function enterChildMode(page: Page, name: string): Promise<void> {
  await page.goto('/qui-joue');
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${name}` })).toBeVisible();
}

/**
 * Passe d'un enfant à un autre PENDANT le mode enfant : le code est demandé
 * avant « qui joue ? » (ADR 0076). `enterChildMode` reste l'arrivée normale,
 * quand aucun enfant n'a encore la main.
 */
export async function switchChild(page: Page, name: string, pin: string): Promise<void> {
  await page.goto('/qui-joue');
  await expect(page.getByRole('heading', { name: 'Code parental', level: 1 })).toBeVisible();
  await unlockWithPin(page, pin);
  await page.getByRole('button', { name: new RegExp(name) }).click();
  await expect(page.getByRole('heading', { name: `Salut ${name}` })).toBeVisible();
}

/**
 * Répond juste à une question, dans la matière demandée.
 *
 * La bonne réponse du jeu de démonstration est toujours la première
 * proposition ; c'est documenté dans `supabase/seed.sql` et les parcours de la
 * phase 2 en dépendent déjà.
 */
export async function answerOneCorrectly(page: Page, subject = 'Français'): Promise<void> {
  await page.goto('/enfant/entrainement');
  await page
    .locator('div.ol-card', { hasText: subject })
    .getByRole('button', { name: 'Commencer' })
    .click();

  await expect(page.getByText('Question 1 sur')).toBeVisible();
  await page.getByRole('radio').first().check();
  await page.getByRole('button', { name: 'Valider ma réponse' }).click();
  await expect(page.getByText('Bien vu !')).toBeVisible();
}

/**
 * Ouvre une page de l'espace parent, en passant le code si on le demande.
 *
 * Pourquoi un helper plutôt qu'un test d'URL : le verrou peut arriver par
 * plusieurs chemins (sortie du mode enfant, délai écoulé), et l'adresse
 * observée juste après `goto` n'est pas toujours celle de la page finalement
 * rendue. La présence du champ de code, elle, ne trompe pas.
 */
export async function openParentSpace(page: Page, path: string, pin: string): Promise<void> {
  await page.goto(path);

  // Le verrou peut arriver après une ou deux redirections (sortie du mode
  // enfant, puis verrou). `count()` rendrait la main avant qu'elles soient
  // finies et le test croirait la page ouverte : on ATTEND la porte, et son
  // absence au bout de trois secondes signifie qu'il n'y en a pas.
  //
  // C'est le TITRE de la porte qu'on attend, et non plus le champ de code.
  // Depuis que les deux formulaires de suppression redemandent le code
  // parental (ADR 0055), un champ « Code parental » existe aussi sur
  // `/espace-parent/reglages` et sur la page d'un profil : le helper croyait
  // la porte encore fermée, remplissait le champ de la suppression et
  // cherchait un bouton « Valider » qui n'y est pas. Le titre de niveau 1,
  // lui, n'appartient qu'à la porte — l'écran des réglages n'a « Code
  // parental » qu'en titre de section (niveau 2).
  const gate = page.getByRole('heading', { name: 'Code parental', level: 1 });

  const locked = await gate
    .waitFor({ state: 'visible', timeout: 3000 })
    .then(() => true)
    .catch(() => false);

  if (!locked) return;

  await unlockWithPin(page, pin);
  // ATTENDRE la fin de l'action avant de repartir : `click` rend la main dès
  // que le clic est posé, et un `goto` immédiat interrompt la requête — le
  // cookie du verrou n'est alors jamais écrit, et la page suivante redemande
  // le code. Ce n'était visible que lorsque la page d'arrivée était lente.
  await page.waitForURL((url) => !url.pathname.startsWith('/espace-parent/verrou'));
  await page.goto(path);

  // Le mode enfant et l'espace parent ne sont jamais ouverts en même temps :
  // la sortie du mode enfant peut reposer le verrou une fois.
  const stillLocked = await gate
    .waitFor({ state: 'visible', timeout: 3000 })
    .then(() => true)
    .catch(() => false);

  if (stillLocked) {
    await unlockWithPin(page, pin);
    await page.waitForURL((url) => !url.pathname.startsWith('/espace-parent/verrou'));
    await page.goto(path);
  }
}
