import { expect, test, type Page } from '@playwright/test';
import { adminClient, confirmAction, DEMO_EDITOR, staffSignIn } from './helpers';

/**
 * RIEN DE CE QU'AÏDA TAPE N'EST PERDU NI CHANGÉ SANS UN MOT (lot W1).
 *
 * Chaque test tient à un défaut relevé en portant l'administration sur iOS et
 * Android, et le numéro cité est celui de `docs/brief-w1-defauts-du-site.md`.
 *
 * La clé secrète ne sert qu'au décor qu'un éditeur ne peut pas poser depuis
 * l'écran (une ligne qui disparaît sous ses yeux, une traduction, un badge sans
 * condition) et à vérifier après coup ce que la base a reçu.
 *
 * « 14e » : avant `15-contenu-demo`, qui efface le contenu de démonstration.
 */

const inMain = (page: Page) => page.locator('#contenu');
const save = (page: Page) =>
  inMain(page).getByRole('button', { name: 'Enregistrer', exact: true }).click();

function unique(prefix: string): string {
  return `${prefix}-${Date.now()}-${Math.floor(Math.random() * 1e4)}`;
}

test.beforeEach(async ({ page }) => {
  await staffSignIn(page, DEMO_EDITOR.email, DEMO_EDITOR.password);
});

/** Crée un exercice à deux propositions, et rend son identifiant. */
async function createExercise(page: Page, subject: string): Promise<string> {
  await page.goto('/admin/exercices/nouveau');
  await page.getByLabel("Type d'exercice").selectOption('reformulation');
  await page.getByLabel('Matière', { exact: true }).selectOption(subject);
  await page.getByLabel('Niveau', { exact: true }).selectOption('ce2');
  await page.getByLabel('Consigne').fill(unique('Exercice W1'));
  await page.getByLabel('Proposition 1').fill('La bonne');
  await page.getByLabel('Proposition 2').fill('La mauvaise');
  await page.getByLabel('Explication').fill('Parce que la première.');
  await save(page);
  await page.waitForURL(/\/admin\/exercices\/[0-9a-f-]+\?ok=/);
  return new URL(page.url()).pathname.split('/').at(-1) ?? '';
}

test('n° 1 — une écriture qui ne touche aucune ligne ne dit pas « modifié »', async ({ page }) => {
  const question = unique('Question W1');
  const admin = adminClient();
  const { data, error } = await admin
    .from('faq_items')
    .insert({ question: { fr: question }, answer: { fr: 'Réponse' }, sort_order: 9000 })
    .select('id')
    .single();
  expect(error).toBeNull();

  await page.goto('/admin/faq');
  const row = page.getByRole('row').filter({ hasText: question });
  await expect(row).toBeVisible();

  // La ligne part pendant que l'écran est ouvert : l'écriture suivante ne
  // trouve rien. La base ne rend pas d'erreur, exactement comme quand la RLS
  // écarte une ligne.
  await admin.from('faq_items').delete().eq('id', data?.id);
  await row.getByRole('button', { name: 'Publier', exact: true }).click();

  await expect(page.getByText("Vous n'avez pas accès à cet élément.")).toBeVisible();
  await expect(page.getByText('Statut modifié.')).toBeHidden();
});

test('n° 2 — un exercice d’une matière fermée garde sa matière', async ({ page }) => {
  const admin = adminClient();
  const id = await createExercise(page, 'anglais');

  await admin.from('subjects').update({ is_active: false }).eq('code', 'anglais');
  try {
    await page.goto(`/admin/exercices/${id}`);
    const subject = page.getByLabel('Matière', { exact: true });
    await expect(subject).toHaveValue('anglais');
    await expect(subject.locator('option:checked')).toHaveText('Anglais');

    // Une virgule corrigée, et rien d'autre.
    await page.getByLabel('Explication').fill('Parce que la première, oui.');
    await save(page);
    await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

    const { data } = await admin.from('exercises').select('subject_code').eq('id', id).single();
    expect(data?.subject_code).toBe('anglais');
  } finally {
    await admin.from('subjects').update({ is_active: true }).eq('code', 'anglais');
  }
});

test('n° 4, 5 et 8 — une question refusée garde la saisie, puis se supprime par la fonction', async ({
  page,
}) => {
  const admin = adminClient();
  const question = unique('Question W1');

  await page.goto('/admin/faq?nouvelle=1');
  // Des espaces : le navigateur les accepte, l'action non.
  await page.getByLabel('Question · Français').fill('   ');
  await page.getByLabel('Réponse · Français').fill('Une réponse longue à retaper.');
  await page.getByLabel('Question · Anglais').fill('A question');
  await save(page);

  await expect(page.getByText('Le français est obligatoire : sans lui')).toBeVisible();
  await expect(page.getByLabel('Réponse · Français')).toHaveValue('Une réponse longue à retaper.');
  await expect(page.getByLabel('Question · Anglais')).toHaveValue('A question');

  await page.getByLabel('Question · Français').fill(question);
  await save(page);
  await expect(page.getByText('Question enregistrée.')).toBeVisible();

  const { data: created } = await admin
    .from('faq_items')
    .select('id')
    .eq('question->>fr', question)
    .single();
  const id = String(created?.id);

  // n° 4 : l'arabe n'est pas à l'écran, et l'enregistrement le garde.
  await admin
    .from('faq_items')
    .update({ question: { fr: question, en: 'A question', ar: 'سؤال' } })
    .eq('id', id);
  await page.goto(`/admin/faq?modifier=${id}`);
  await page.getByLabel('Question · Anglais').fill('');
  await save(page);
  await expect(page.getByText('Question enregistrée.')).toBeVisible();
  const { data: kept } = await admin.from('faq_items').select('question').eq('id', id).single();
  expect(kept?.question).toEqual({ fr: question, ar: 'سؤال' });

  // n° 5 : depuis la fiche, le même geste que depuis la liste.
  await page.goto(`/admin/faq?modifier=${id}`);
  await confirmAction(
    page.locator('.ol-card', { hasText: 'Une question supprimée ne se récupère pas' }),
    'Supprimer',
    question,
  );
  await expect(page.getByText('Élément supprimé.')).toBeVisible();

  const { data: line } = await admin
    .from('admin_audit_log')
    .select('entity_type')
    .eq('action', 'content_deleted')
    .eq('entity_id', id);
  expect(line).toHaveLength(1);
});

test('un brouillon se supprime après confirmation, qui montre sa consigne', async ({ page }) => {
  const id = await createExercise(page, 'francais');
  const prompt = await page.getByLabel('Consigne').inputValue();

  await confirmAction(page, 'Supprimer', prompt);
  await expect(page.getByText('Élément supprimé.')).toBeVisible();

  const { data } = await adminClient().from('exercises').select('id').eq('id', id);
  expect(data).toHaveLength(0);
});

test('n° 5 — une question publiée ne se supprime plus depuis sa fiche', async ({ page }) => {
  const { data } = await adminClient()
    .from('faq_items')
    .select('id')
    .eq('status', 'published')
    .order('sort_order')
    .limit(1)
    .single();

  await page.goto(`/admin/faq?modifier=${data?.id}`);
  const card = page.locator('.ol-card', { hasText: 'Une question supprimée ne se récupère pas' });
  const button = card.getByRole('button', { name: 'Supprimer' });
  // Rien à ouvrir : le bouton est inerte et porte le motif.
  await expect(card.locator('details.ol-confirm')).toHaveCount(0);
  await expect(button).toBeDisabled();
  await expect(button).toHaveAccessibleDescription(/Non supprimable/);
});

test('n° 8 — une matière refusée garde la saisie, case décochée comprise', async ({ page }) => {
  await page.goto('/admin/matieres?modifier=francais');
  await page.getByLabel('Libellé', { exact: true }).fill('   ');
  await page.getByLabel('Libellé court').fill('Fr.');
  await page.getByLabel('Proposée aux élèves').uncheck();
  await save(page);

  await expect(page.getByText('Le français est obligatoire : sans lui')).toBeVisible();
  await expect(page.getByLabel('Libellé court')).toHaveValue('Fr.');
  await expect(page.getByLabel('Proposée aux élèves')).not.toBeChecked();
});

test('n° 3 et 8 — un thème refusé garde la saisie, et sa description se vide', async ({ page }) => {
  const admin = adminClient();
  const slug = unique('theme-w1');

  await page.goto('/admin/themes?nouveau=1');
  await page.getByLabel('Identifiant', { exact: true }).fill('Pas Valide');
  await page.getByLabel('Libellé', { exact: true }).fill('Un thème');
  await page.getByLabel('Description', { exact: true }).fill('Une description.');
  await page.getByLabel("Ordre d'affichage").fill('900');
  await save(page);

  await expect(page.getByText('Identifiant invalide')).toBeVisible();
  await expect(page.getByLabel('Description', { exact: true })).toHaveValue('Une description.');
  await expect(page.getByLabel("Ordre d'affichage")).toHaveValue('900');

  await page.getByLabel('Identifiant', { exact: true }).fill(slug);
  await save(page);
  await expect(page.getByText('Élément créé.')).toBeVisible();

  try {
    // n° 3 : l'anglais est rempli. Vider le français laissait une traduction
    // seule, que la base refuse.
    await admin
      .from('themes')
      .update({ description: { fr: 'Une description.', en: 'A description.' } })
      .eq('slug', slug);
    await page.goto(`/admin/themes?modifier=${slug}`);
    await page.getByLabel('Description', { exact: true }).fill('');
    await save(page);
    await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

    const { data } = await admin.from('themes').select('description').eq('slug', slug).single();
    expect(data?.description).toBeNull();
  } finally {
    await admin.from('themes').delete().eq('slug', slug);
  }
});

test('n° 6, 7 et 8 — un badge garde la saisie, sa matière, et son absence de condition', async ({
  page,
}) => {
  const admin = adminClient();
  const code = unique('badge-w1');

  await page.goto('/admin/badges?nouveau=1');
  await page.getByLabel('Identifiant', { exact: true }).fill(code);
  await page.getByLabel('Nom affiché').fill('Badge W1');
  await page.getByLabel("Comment on le gagne, dit à l'enfant").fill('En travaillant.');
  await page.getByLabel("Nom d'icône").fill('star');
  await page.getByLabel('Condition', { exact: true }).selectOption('subject_mastery');
  await save(page);

  // Un taux de réussite sans matière : le reproche est sur le champ.
  const subject = page.getByLabel('Matière', { exact: true });
  await expect(subject).toHaveAttribute('aria-invalid', 'true');
  await expect(page.getByLabel('Nom affiché')).toHaveValue('Badge W1');
  await expect(page.getByLabel('Condition', { exact: true })).toHaveValue('subject_mastery');

  await page.getByLabel('Condition', { exact: true }).selectOption('correct_answers');
  await subject.selectOption('anglais');
  await save(page);
  await expect(page.getByText('Élément créé.')).toBeVisible();

  try {
    // n° 7 : la phrase nomme la matière.
    await expect(page.getByRole('row').filter({ hasText: code })).toContainText(
      '1 bonne réponse · Anglais',
    );

    // n° 6 : corriger le nom d'un badge sans condition ne lui en donne pas.
    await admin.from('badges').update({ rule: null }).eq('code', code);
    await page.goto(`/admin/badges?modifier=${code}`);
    await expect(page.getByLabel('Condition', { exact: true })).toHaveValue('');
    await page.getByLabel('Nom affiché').fill('Badge W1 corrigé');
    await save(page);
    await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

    const { data } = await admin.from('badges').select('label, rule').eq('code', code).single();
    expect(data).toEqual({ label: { fr: 'Badge W1 corrigé' }, rule: null });
  } finally {
    await admin.from('badges').delete().eq('code', code);
  }
});

test('n° 9 — une section à moitié remplie est refusée, dans les deux langues', async ({ page }) => {
  await page.goto('/admin/lecons/nouveau');
  await page.getByLabel("Identifiant d'adresse").fill(unique('lecon-w1'));
  await page.getByLabel('Titre', { exact: true }).fill('Une leçon');
  await page.getByLabel('Résumé').fill('Ce qu’elle apprend.');
  await page.getByLabel('Titre de la section 1').fill('Première');
  await page.getByLabel('Contenu de la section 1').fill('Un contenu.');
  await page.getByLabel('Titre de la section 2').fill('Un titre sans contenu');
  await save(page);

  await expect(page.getByText('Contenu de la section 2 · Champ obligatoire')).toBeVisible();
  await expect(page.getByLabel('Contenu de la section 2')).toHaveAttribute('aria-invalid', 'true');
  await expect(page.getByLabel('Titre de la section 2')).toHaveValue('Un titre sans contenu');

  await page.getByLabel('Contenu de la section 2').fill('Le voilà.');
  await save(page);
  await page.waitForURL(/\/admin\/lecons\/[0-9a-f-]+\?ok=/);
  await expect(page.getByLabel('Titre de la section 2')).toHaveValue('Un titre sans contenu');

  // En anglais aussi, et dans l'autre sens : un contenu sans titre.
  await page.goto(`${new URL(page.url()).pathname}?lang=en`);
  await page.getByLabel('Titre', { exact: true }).fill('A lesson');
  await page.getByLabel('Résumé').fill('What it teaches.');
  await page.getByLabel('Contenu de la section 1').fill('A body without a title.');
  await save(page);

  await expect(page.getByLabel('Titre de la section 1')).toHaveAttribute('aria-invalid', 'true');
  await expect(page.getByLabel('Contenu de la section 1')).toHaveValue('A body without a title.');
});

test('n° 10 — un exercice à six propositions les garde toutes', async ({ page }) => {
  const admin = adminClient();
  const id = await createExercise(page, 'francais');
  await expect(page.getByLabel('Proposition 4')).toBeVisible();
  await expect(page.getByLabel('Proposition 5')).toBeHidden();

  const choices = ['a', 'b', 'c', 'd', 'e', 'f'].map((choice) => ({
    id: choice,
    label: `Choix ${choice}`,
  }));
  const { error } = await admin
    .from('exercises')
    .update({ content: { fr: { prompt: 'Six choix', explanation: 'Oui.', choices } } })
    .eq('id', id);
  expect(error).toBeNull();

  await page.goto(`/admin/exercices/${id}`);
  await expect(page.getByLabel('Proposition 6')).toHaveValue('Choix f');
  await page.locator('select[name="correct"]').selectOption('f');
  await save(page);
  await expect(page.getByText('Modifications enregistrées.')).toBeVisible();

  const { data } = await admin.from('exercises').select('content').eq('id', id).single();
  expect(data?.content).toEqual({
    fr: { prompt: 'Six choix', explanation: 'Oui.', choices },
  });
  await expect(page.locator('select[name="correct"]')).toHaveValue('f');

  // L'export n'a que quatre colonnes : il le dit avant de donner le fichier, et
  // l'exercice n'y est pas coupé, il n'y est pas.
  await page.goto('/admin/export/exercise');
  await expect(page).toHaveURL(/\/admin\/import\?laisses=[1-9]\d*$/);
  await expect(page.getByText('plus de quatre propositions')).toBeVisible();
  const others = page.getByRole('link', { name: 'Exporter les autres exercices' });
  const response = await page.request.get((await others.getAttribute('href')) ?? '');
  expect(response.headers()['content-type']).toContain('text/csv');
  const csv = await response.text();
  expect(csv).toContain('choice_4');
  expect(csv).not.toContain('Six choix');
});

test('n° 11 — un export rend plus de mille lignes', async ({ page }) => {
  const admin = adminClient();
  const prefix = unique('export-w1');
  const texts = Array.from({ length: 1001 }, (_, index) => ({
    slug: `${prefix}-${index}`,
    subject_code: 'francais',
    level_code: 'ce2',
    theme_slug: 'vie-quotidienne',
    title: { fr: `Texte ${index}` },
    body: { fr: 'Un corps.' },
  }));
  const { error } = await admin.from('texts').insert(texts);
  expect(error).toBeNull();

  try {
    const response = await page.request.get('/admin/export/text');
    expect(response.status()).toBe(200);
    const slugs = (await response.text())
      .split('\r\n')
      .map((line) => line.split(';')[0] ?? '')
      .filter((slug) => slug.startsWith(prefix));
    expect(slugs).toHaveLength(1001);
    expect(new Set(slugs).size).toBe(1001);
  } finally {
    const { error: left } = await admin.from('texts').delete().like('slug', `${prefix}-%`);
    expect(left).toBeNull();
  }
});

test('n° 12 — un export qui échoue ramène à une page, avec le motif', async ({ page }) => {
  await page.goto('/admin/export/inconnu');
  await expect(page).toHaveURL(/\/admin\/import\?e=error\.OL035$/);
  await expect(page.getByText("Type d'élément inconnu.")).toBeVisible();
});

test('n° 13 — un CSV qui n’est pas en UTF-8 est refusé avant d’être lu', async ({ page }) => {
  const line = `${unique('accents-w1')};francais;ce2;vie-quotidienne;L'élève;Un corps relevé.`;
  const content = `slug;subject_code;level_code;theme_slug;title_fr;body_fr\r\n${line}\r\n`;

  await page.goto('/admin/import');
  const panel = page.locator('div.ol-card').filter({ has: page.locator('#fichier-text') });
  const choose = (encoding: 'latin1' | 'utf8') =>
    panel.locator('input[type="file"]').setInputFiles({
      name: 'textes.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(content, encoding),
    });

  await choose('latin1');
  await expect(panel.getByText('enregistrez-le au format « CSV UTF-8 »')).toBeVisible();
  await expect(panel.getByRole('button', { name: /Importer/ })).toBeHidden();

  await choose('utf8');
  await expect(panel.getByText('1 ligne lue : 1 prête, 0 à corriger.')).toBeVisible();
  await expect(panel.getByText('enregistrez-le au format « CSV UTF-8 »')).toBeHidden();
});
