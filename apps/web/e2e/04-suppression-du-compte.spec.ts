import { expect, test } from '@playwright/test';
import {
  acceptConsent,
  addFirstChild,
  adminClient,
  createPin,
  signUpAndConfirm,
  uniqueEmail,
  userIdByEmail,
} from './helpers';

/**
 * RGPD : la suppression du compte efface tout, et on le vérifie en contournant
 * la RLS avec la clé secrète. Sans ce contournement, le test serait vide de
 * sens : un client soumis à la RLS ne verrait rien de toute façon, compte
 * supprimé ou non.
 */
test('la suppression du compte efface le parent, ses enfants et son consentement', async ({
  page,
}) => {
  const email = uniqueEmail('suppression');

  await signUpAndConfirm(page, email);
  await acceptConsent(page);
  await createPin(page, '5566');
  await addFirstChild(page, 'Sira', '2nde');

  const userId = (await userIdByEmail(email)) as string;
  expect(userId).toBeTruthy();

  const admin = adminClient();
  const before = await admin.from('children').select('id').eq('parent_id', userId);
  expect(before.data?.length).toBe(1);

  await page.goto('/espace-parent/reglages');

  // Première confirmation oubliée : refus, et rien n'est supprimé.
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();
  await expect(page.getByRole('status')).toContainText('définitive');

  // Mot de confirmation faux : refus également.
  await page.getByLabel('Je comprends que la suppression est définitive').check();
  await page.getByLabel('Pour confirmer, saisissez SUPPRIMER').fill('SUPPRIME');
  await page.getByLabel('Code parental').fill('5566');
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();
  await expect(page.getByRole('status')).toContainText('ne correspond pas');

  // Mot juste, mais CODE PARENTAL faux : la base refuse, et rien n'est
  // supprimé. La garde est dans `delete_account`, pas dans l'écran (ADR 0055).
  await page.getByLabel('Je comprends que la suppression est définitive').check();
  await page.getByLabel('Pour confirmer, saisissez SUPPRIMER').fill('SUPPRIMER');
  await page.getByLabel('Code parental').fill('1111');
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();
  await expect(page.getByRole('status')).toContainText('Code incorrect');

  const afterWrongPin = await admin.from('children').select('id').eq('parent_id', userId);
  expect(afterWrongPin.data?.length).toBe(1);

  const still = await admin.from('children').select('id').eq('parent_id', userId);
  expect(still.data?.length).toBe(1);

  // Les confirmations, le code parental, et la connexion est récente : la base
  // accepte.
  await page.getByLabel('Je comprends que la suppression est définitive').check();
  await page.getByLabel('Pour confirmer, saisissez SUPPRIMER').fill('SUPPRIMER');
  await page.getByLabel('Code parental').fill('5566');
  await page.getByRole('button', { name: 'Supprimer définitivement mon compte' }).click();

  await expect(page.getByRole('status')).toContainText('Compte supprimé');

  // Plus rien, nulle part.
  const parents = await admin.from('parents').select('id').eq('id', userId);
  expect(parents.data?.length).toBe(0);

  const children = await admin.from('children').select('id').eq('parent_id', userId);
  expect(children.data?.length).toBe(0);

  const consents = await admin.from('consents').select('id').eq('parent_id', userId);
  expect(consents.data?.length).toBe(0);

  expect(await userIdByEmail(email)).toBeNull();

  // La trace de suppression existe, et ne contient aucune donnée personnelle.
  const { data: events } = await admin
    .from('account_deletion_events')
    .select('children_count, deleted_by, occurred_at')
    .order('occurred_at', { ascending: false })
    .limit(1);
  expect(events?.[0]?.deleted_by).toBe('parent');
  expect(events?.[0]?.children_count).toBe(1);

  // La session a été fermée : les pages réservées renvoient à la connexion.
  await page.goto('/espace-parent');
  await expect(page).toHaveURL(/\/connexion/);
});
