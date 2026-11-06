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
