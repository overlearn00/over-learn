import { createHmac } from 'node:crypto';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import type { Page } from '@playwright/test';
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

  await page.goto('/admin/securite?nouveau=1');
  const secret = (await page.locator('p.ol-reading').first().innerText()).trim();
  STAFF_SECRETS.set(email, secret);
  await submitCode(page, secret, "Confirmer l'inscription");
}

/**
 * Entre un code, en évitant la fin de fenêtre.
 *
 * Un code calculé à la vingt-neuvième seconde d'un pas de trente peut être
 * périmé au moment où le serveur le lit. Plutôt qu'un test qui échoue une fois
 * sur trente, on attend le pas suivant.
 */
async function submitCode(page: Page, secret: string, button: string): Promise<void> {
  const remaining = 30 - (Math.floor(Date.now() / 1000) % 30);
  if (remaining < 3) {
    await new Promise((resolve) => setTimeout(resolve, remaining * 1000 + 500));
  }

  await page.getByLabel('Code à six chiffres').fill(totpCode(secret));
  await page.getByRole('button', { name: button }).click();
  await page.waitForURL(/\/admin(\?|$)/);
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
