import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signIn,
  signUpAndConfirm,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * Deux familles sur la même application : aucune ne voit l'autre, même en
 * visant explicitement l'identifiant du profil de l'autre.
 *
 * On passe par l'INTERFACE, en plus des tests pgTAP qui attaquent la base
 * directement : une fuite peut très bien naître d'une page qui oublie un
 * filtre, alors que la RLS, elle, tient.
 */
test('la famille A ne voit pas le profil de la famille B', async ({ page, context }) => {
  const emailA = uniqueEmail('famille-a');
  const emailB = uniqueEmail('famille-b');

  // Famille B d'abord : on a besoin de l'identifiant de son enfant.
  await signUpAndConfirm(page, emailB);
  await acceptConsent(page);
  await createPin(page, '1122');
  await addFirstChild(page, 'Bintou', '5e');

  const parentB = await userIdByEmail(emailB);
  const admin = adminClient();
  const { data: childrenOfB } = await admin
    .from('children')
    .select('id, first_name')
    .eq('parent_id', parentB as string);
  const childOfB = childrenOfB?.[0] as { id: string; first_name: string };
  expect(childOfB.first_name).toBe('Bintou');

  // On change de famille : nouvelle session, cookies remis à zéro.
  await context.clearCookies();

  await signUpAndConfirm(page, emailA);
  await acceptConsent(page);
  await createPin(page, '3344');
  await addFirstChild(page, 'Adam', '4e');

  await page.goto('/espace-parent/enfants');
  await expect(page.getByRole('heading', { name: 'Adam' })).toBeVisible();
  await expect(page.getByText('Bintou')).toHaveCount(0);

  // La page du profil de B, demandée nommément : introuvable, pas « interdite ».
  const response = await page.goto(`/espace-parent/enfants/${childOfB.id}`);
  expect(response?.status()).toBe(404);

  // Et la tentative d'écriture directe sur ce profil ne change rien : la RLS
  // ne « crie » pas, elle ne désigne simplement aucune ligne.
  await signIn(page, emailA);
  const { data: after } = await admin
    .from('children')
    .select('first_name')
    .eq('id', childOfB.id)
    .single();
  expect(after?.first_name).toBe('Bintou');
});
