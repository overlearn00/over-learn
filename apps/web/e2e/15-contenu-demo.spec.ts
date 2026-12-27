import { expect, test } from '@playwright/test';
import { adminClient, confirmAction, DEMO_ADMIN, staffSignIn } from './helpers';

/**
 * SUPPRESSION DU CONTENU DE DÉMONSTRATION.
 *
 * CE FICHIER TOURNE EN DERNIER, et son nom le garantit (Playwright joue les
 * fichiers dans l'ordre alphabétique, avec un seul worker dans ce projet). Ce
 * n'est pas un détail de confort : il efface le contenu dont TOUS les autres
 * parcours dépendent. Placé plus haut, il les ferait échouer tous.
 *
 * Conséquence locale : après cette suite, la base n'a plus de contenu de
 * démonstration. Relancer les tests demande donc un `supabase db reset`. En CI,
 * chaque exécution part d'une pile neuve.
 *
 * Pourquoi ce test existe quand même : la fonction `delete_demo_content`
 * existait depuis la phase 0 et AUCUN écran ne l'appelait. Une fonction que
 * personne ne peut déclencher n'est pas une fonctionnalité.
 */
test('un administrateur supprime le contenu de démonstration en confirmant son geste', async ({
  page,
}) => {
  const admin = adminClient();

  const { count: demoBefore } = await admin
    .from('exercises')
    .select('id', { count: 'exact', head: true })
    .eq('is_demo', true);

  expect(demoBefore ?? 0).toBeGreaterThan(0);

  await staffSignIn(page, DEMO_ADMIN.email, DEMO_ADMIN.password);

  await page.goto('/admin/simulation');
  await expect(page.getByRole('heading', { name: 'Contenu de démonstration' })).toBeVisible();

  await confirmAction(page, 'Supprimer le contenu de démonstration', 'Contenu de démonstration');

  // Le compte rendu porte des CHIFFRES : « supprimé » sans chiffre laisse
  // croire que rien n'a bougé quand le contenu était déjà parti.
  await expect(page.getByRole('status')).toContainText('Contenu de démonstration supprimé');
  await expect(page.getByRole('status')).toContainText(String(demoBefore ?? 0));

  const { count: demoAfter } = await admin
    .from('exercises')
    .select('id', { count: 'exact', head: true })
    .eq('is_demo', true);

  expect(demoAfter).toBe(0);

  const { count: demoTexts } = await admin
    .from('texts')
    .select('id', { count: 'exact', head: true })
    .eq('is_demo', true);

  expect(demoTexts).toBe(0);

  // CE QUI COMPTE AUTANT : le contenu qui n'est PAS de démonstration reste.
  // Les parcours précédents ont importé et publié des textes ; ils doivent
  // encore être là.
  const { count: kept } = await admin
    .from('texts')
    .select('id', { count: 'exact', head: true })
    .eq('is_demo', false);

  expect(kept ?? 0).toBeGreaterThan(0);
});
