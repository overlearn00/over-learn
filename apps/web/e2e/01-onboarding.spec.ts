import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  unlockWithPin,
} from './helpers';

/**
 * Le parcours d'entrée, dans l'ordre imposé par la base :
 * inscription → confirmation de l'adresse → consentement → code parental →
 * premier profil enfant → mode enfant.
 *
 * Ce test vaut surtout par ce qu'il refuse : on vérifie aussi qu'un compte qui
 * n'a pas consenti ne peut PAS créer de profil enfant par l'API, même en
 * contournant l'interface.
 */
test('inscription, consentement, code parental, premier enfant', async ({ page }) => {
  const email = uniqueEmail('parcours');
  const pin = '4731';

  await signUpAndConfirm(page, email);

  // La porte de consentement s'impose avant tout le reste.
  await expect(page).toHaveURL(/\/bienvenue$/);

  // Même en visant une page interne, on y revient.
  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/bienvenue$/);

  await acceptConsent(page);
  await expect(page).toHaveURL(/\/bienvenue\/code$/);

  // Code mal confirmé : message, et on reste sur place.
  await page.getByLabel('Code parental', { exact: true }).fill(pin);
  await page.getByLabel('Confirmer le code').fill('9999');
  await page.getByRole('button', { name: 'Enregistrer le code' }).click();
  await expect(page.getByRole('status')).toContainText('ne sont pas identiques');

  await createPin(page, pin);
  await expect(page).toHaveURL(/\/bienvenue\/enfant$/);

  await addFirstChild(page, 'Nour', 'cm1');

  // Qui joue ? puis le mode enfant.
  await expect(page).toHaveURL(/\/qui-joue/);
  await page.getByRole('button', { name: /Nour/ }).click();
  await expect(page.getByRole('heading', { name: 'Salut Nour' })).toBeVisible();
  // Le niveau n'est plus sur l'accueil : la maquette de la design v1 y met la
  // salutation, la série et l'exercice du jour. Il reste affiché sur l'onglet
  // « Exercices », qui est l'endroit où il sert.
  await page.getByRole('link', { name: 'Exercices' }).click();
  await expect(page.getByText('CM1')).toBeVisible();
  await page.getByRole('link', { name: 'Accueil' }).click();

  // En mode enfant, aucun bouton de déconnexion : l'enfant ne doit pas pouvoir
  // sortir le parent de sa session.
  await expect(page.getByRole('button', { name: 'Se déconnecter' })).toHaveCount(0);

  // Sortir du mode enfant demande le code. Depuis le design v2, la sortie est
  // dans le menu de profil : on l'ouvre d'abord. C'est un geste d'adulte, et il
  // n'a plus le même poids visuel que « Mes badges » au bas de l'accueil.
  await page.getByRole('group').filter({ hasText: 'Nour' }).getByText('Nour').click();
  await page.getByRole('button', { name: 'Sortir du mode enfant' }).click();
  await expect(page).toHaveURL(/\/espace-parent\/verrou/);

  await unlockWithPin(page, pin);
  await expect(page.getByRole('heading', { name: 'Espace parent' })).toBeVisible();
  await expect(page.getByText('La progression', { exact: false }).first()).toBeVisible();
});

test("un compte sans consentement ne peut pas créer de profil enfant, même hors de l'interface", async () => {
  const email = uniqueEmail('sans-consentement');
  const admin = adminClient();

  const { data: created, error } = await admin.auth.admin.createUser({
    email,
    password: 'mot-de-passe-de-test-1',
    email_confirm: true,
  });
  expect(error).toBeNull();
  const userId = created.user?.id as string;

  // Client authentifié « normal » : clé publiable, soumis à la RLS et aux
  // triggers. C'est exactement ce qu'un script hostile aurait en main.
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL as string;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY as string;
  const { createClient } = await import('@supabase/supabase-js');
  const client = createClient(url, key, { auth: { persistSession: false } });

  const signIn = await client.auth.signInWithPassword({
    email,
    password: 'mot-de-passe-de-test-1',
  });
  expect(signIn.error).toBeNull();

  const insert = await client
    .from('children')
    .insert({ parent_id: userId, first_name: 'Interdit', level_code: 'cp' });

  // OL003 : consentement requis. La règle est dans la base, donc elle tient
  // quel que soit le client.
  expect(insert.error?.code).toBe('OL003');

  await admin.auth.admin.deleteUser(userId);
});
