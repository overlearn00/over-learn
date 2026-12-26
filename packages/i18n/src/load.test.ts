/**
 * PREUVE DU REPLI : la panne de base dégrade le site, elle ne l'éteint pas.
 *
 * Ces cas s'exécutent sans base, sans navigateur et sans Docker : un client
 * Supabase factice rend soit une erreur, soit des lignes. Node 24 lit le
 * TypeScript directement ; `scripts/crochet-tests-node.mjs` lui fait résoudre
 * les imports comme le bundler, donc ce test lit le code de production tel
 * qu'il partira.
 *
 * Les deux sens sont vérifiés, et c'est le point : qu'une panne rende le
 * français embarqué ne prouve rien si une base saine le rend aussi — on
 * pourrait servir le fichier tout le temps sans que personne le voie.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@over-learn/db';
import bundled from '../fallback.fr.json';
import { createServerTranslator, loadUiStrings } from './load';

/** Une clé qui existe dans le repli embarqué, avec sa valeur générée. */
const KEY = 'admin.action.edit';
const BUNDLED_VALUE = bundled[KEY];

/** La même clé, telle qu'une base vivante la rendrait — volontairement différente. */
const BASE_VALUE = 'Corriger';

interface Read {
  data: unknown;
  error: unknown;
  count?: number;
}

/** Client Supabase réduit à ce que `loadUiStrings` appelle. */
function fakeClient(read: (from: number, to: number) => Promise<Read>): SupabaseClient {
  const query = { in: () => query, order: () => query, range: read };
  return { from: () => ({ select: () => query }) } as unknown as SupabaseClient;
}

/** Comme PostgREST : mille lignes au plus par réponse, et le total annoncé. */
function rows(entries: { key: string; lang: string; value: string }[]) {
  return (from: number, to: number): Promise<Read> =>
    Promise.resolve({
      data: entries.slice(from, Math.min(to + 1, from + 1000)),
      error: null,
      count: entries.length,
    });
}

/** Exécute en captant la sortie d'erreur du serveur : la trace fait partie du contrat. */
async function withErrorLog<T>(run: () => Promise<T>): Promise<{ value: T; lines: string[] }> {
  const lines: string[] = [];
  const original = console.error;
  console.error = (...args: unknown[]) => {
    lines.push(args.map(String).join(' '));
  };
  try {
    return { value: await run(), lines };
  } finally {
    console.error = original;
  }
}

test('le repli embarqué n’est pas la valeur de la base : sinon ces cas ne prouvent rien', () => {
  assert.equal(typeof BUNDLED_VALUE, 'string');
  assert.notEqual(BUNDLED_VALUE, BASE_VALUE);
});

test('lecture impossible : le français embarqué est rendu, rien n’est levé', async () => {
  const client = fakeClient(() =>
    Promise.resolve({
      data: null,
      // L'erreur réellement vue le 2026-11-06 sur le premier déploiement.
      error: { message: "Could not find the table 'public.ui_strings'", code: '42P01' },
    }),
  );

  const { value: t, lines } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  assert.equal(t(KEY), BUNDLED_VALUE);
  assert.equal(lines.length, 1);
  assert.match(lines[0] ?? '', /^\[i18n\] lecture de ui_strings impossible/);
  assert.match(lines[0] ?? '', /42P01/);
  assert.match(lines[0] ?? '', /public\.ui_strings/);
});

test('lecture impossible : `degraded` le dit, pour ne pas la confondre avec une base vide', async () => {
  const broken = await withErrorLog(() =>
    loadUiStrings(
      fakeClient(() => Promise.resolve({ data: null, error: { message: 'injoignable' } })),
      'fr',
    ),
  );
  assert.equal(broken.value.degraded, true);
  assert.deepEqual(broken.value.french, {});

  const empty = await withErrorLog(() => loadUiStrings(fakeClient(rows([])), 'fr'));
  assert.equal(empty.value.degraded, false);
  assert.equal(empty.lines.length, 0);
});

test('un client qui lève est traité comme une panne, pas comme un 500', async () => {
  const client = fakeClient(() => Promise.reject(new Error('fetch failed')));

  const { value: t, lines } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  assert.equal(t(KEY), BUNDLED_VALUE);
  assert.equal(lines.length, 1);
  assert.match(lines[0] ?? '', /fetch failed/);
});

test('base saine : le texte de la base l’emporte sur le fichier embarqué', async () => {
  const client = fakeClient(rows([{ key: KEY, lang: 'fr', value: BASE_VALUE }]));

  const { value: t, lines } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  assert.equal(t(KEY), BASE_VALUE);
  assert.equal(lines.length, 0);
});

test('base saine : la langue demandée l’emporte sur le français de la base', async () => {
  const client = fakeClient(
    rows([
      { key: KEY, lang: 'fr', value: BASE_VALUE },
      { key: KEY, lang: 'en', value: 'Edit' },
    ]),
  );

  const { value: t } = await withErrorLog(() => createServerTranslator(client, 'en'));

  assert.equal(t(KEY), 'Edit');
});

test('lecture partielle : des lignes accompagnées d’une erreur sont jetées en bloc', async () => {
  const client = fakeClient(() =>
    Promise.resolve({
      data: [{ key: KEY, lang: 'fr', value: BASE_VALUE }],
      error: { message: 'canceling statement due to statement timeout', code: '57014' },
    }),
  );

  const { value: t, lines } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  // Pas de page mi-base mi-fichier : le fichier embarqué porte TOUT.
  assert.equal(t(KEY), BUNDLED_VALUE);
  assert.equal(lines.length, 1);
});

test('au-delà de mille lignes, tous les textes sont lus', async () => {
  const many = ['en', 'fr'].flatMap((lang) =>
    Array.from({ length: 1187 }, (_, n) => ({ key: `cle.${n}`, lang, value: `${lang} ${n}` })),
  );

  const { value, lines } = await withErrorLog(() => loadUiStrings(fakeClient(rows(many)), 'en'));

  assert.equal(Object.keys(value.requested).length, 1187);
  assert.equal(Object.keys(value.french).length, 1187);
  assert.equal(value.french['cle.1186'], 'fr 1186');
  assert.equal(lines.length, 0);
});

test('une réponse coupée se dit, au lieu de passer pour complète', async () => {
  const client = fakeClient(() =>
    Promise.resolve({
      data: [{ key: KEY, lang: 'fr', value: BASE_VALUE }],
      error: null,
      count: 2,
    }),
  );

  const { value, lines } = await withErrorLog(() => loadUiStrings(client, 'fr'));

  assert.equal(value.degraded, true);
  assert.match(lines[0] ?? '', /1 lignes lues sur 2/);
});

test('une valeur vide en base ne masque pas le texte embarqué', async () => {
  const client = fakeClient(rows([{ key: KEY, lang: 'fr', value: '   ' }]));

  const { value: t } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  assert.equal(t(KEY), BUNDLED_VALUE);
});

test('un texte du repli français garde la règle de pluriel française', async () => {
  // En français 0 est un singulier (« 0 exercice »), en anglais un pluriel
  // (« 0 exercices »). Base tombée, page demandée en anglais : le texte servi
  // est français, donc c'est la règle française qui s'applique.
  const client = fakeClient(() =>
    Promise.resolve({ data: null, error: { message: 'injoignable' } }),
  );

  const { value: t } = await withErrorLog(() => createServerTranslator(client, 'en'));

  assert.equal(t('admin.home.coverage.exercises', { count: 0 }), '0 exercice');
});

test('une clé inconnue partout ne sort jamais brute à l’écran', async () => {
  const client = fakeClient(rows([]));

  const { value: t } = await withErrorLog(() => createServerTranslator(client, 'fr'));

  assert.equal(t('cle.qui.n.existe.nulle.part'), '');
  assert.ok(t.missing.has('cle.qui.n.existe.nulle.part'));
});
