/**
 * PREUVE EN VRAIE CONCURRENCE : cinq essais de code parental, même simultanés.
 *
 * pgTAP joue tout dans une seule transaction : il ne peut pas montrer deux appels en
 * même temps. Ce script en lance deux cents par l'API de la base LOCALE, et compte.
 *
 *   node scripts/preuve-code-parental-simultane.mjs
 *
 * Il lit `supabase status`, refuse toute adresse qui n'est pas locale, et supprime le
 * compte qu'il a créé.
 */
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';

const CALLS = 200;
const MAX_FAILED = 5;
const PIN = '7391';

const cli = process.env.SUPABASE_CLI ?? 'supabase';
const status = execFileSync(cli, ['status', '-o', 'env'], { encoding: 'utf8' });
const read = (name) => status.match(new RegExp(`^${name}="?([^"\\n]+)"?$`, 'm'))?.[1] ?? '';
const url = read('API_URL');
const publishable = read('PUBLISHABLE_KEY');
const secret = read('SECRET_KEY');

if (!/^http:\/\/(127\.0\.0\.1|localhost):/.test(url)) {
  console.error(`Base locale attendue, trouvé : ${url || 'rien'}.`);
  process.exit(1);
}

async function call(path, body, key, token, method = 'POST') {
  const headers = { apikey: key, 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(`${url}${path}`, {
    method,
    headers,
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  const text = await response.text();
  return { ok: response.ok, body: text ? JSON.parse(text) : null };
}

const email = `concurrence.${randomUUID()}@overlearn.test`;
const password = randomUUID();
const created = await call(
  '/auth/v1/admin/users',
  { email, password, email_confirm: true },
  secret,
  secret,
);
if (!created.ok) throw new Error('Compte de test non créé.');

let failures = 0;
function expect(label, actual, wanted) {
  const good = actual === wanted;
  if (!good) failures += 1;
  console.log(`${good ? '✓' : '✗'} ${label} : ${actual} (attendu ${wanted})`);
}

try {
  const session = await call(
    '/auth/v1/token?grant_type=password',
    { email, password },
    publishable,
  );
  const token = session.body.access_token;
  const rpc = (name, args) => call(`/rest/v1/rpc/${name}`, args, publishable, token);

  expect('code défini', (await rpc('set_parent_pin', { p_new_pin: PIN })).body, 'ok');

  /** Combien d'appels ont vraiment comparé le code, et combien ont trouvé porte close. */
  async function burst(run) {
    const results = await Promise.all(Array.from({ length: CALLS }, (_, n) => run(n)));
    return {
      compared: results.filter(({ ok }) => ok).length,
      refused: results.filter(({ body }) => body?.code === 'OL001').length,
    };
  }
  const wrong = (n) => String(1000 + n);
  const reset = async () => {
    const cleared = await rpc('reset_parent_pin', { p_new_pin: PIN });
    if (cleared.body !== 'ok') throw new Error('Remise à zéro refusée.');
  };

  const verify = await burst((n) => rpc('verify_parent_pin', { p_pin: wrong(n) }));
  expect('verify_parent_pin, essais comparés', verify.compared, MAX_FAILED);
  expect('verify_parent_pin, essais refusés', verify.refused, CALLS - MAX_FAILED);

  await reset();
  const change = await burst((n) =>
    rpc('set_parent_pin', { p_new_pin: '8888', p_current_pin: wrong(n) }),
  );
  expect('set_parent_pin, essais comparés', change.compared, MAX_FAILED);

  await reset();
  const word = await call(
    '/rest/v1/ui_strings?key=eq.settings.delete.keyword&lang=eq.fr&select=value',
    null,
    publishable,
    null,
    'GET',
  );
  const removal = await burst((n) =>
    rpc('delete_account', {
      p_parent_id: created.body.id,
      p_confirmation: word.body[0].value,
      p_pin: wrong(n),
    }),
  );
  expect('delete_account, essais comparés', removal.compared, MAX_FAILED);

  await reset();
  expect('le bon code ouvre', (await rpc('verify_parent_pin', { p_pin: PIN })).body, 'ok');
} finally {
  await call(`/auth/v1/admin/users/${created.body.id}`, null, secret, secret, 'DELETE');
}

process.exit(failures === 0 ? 0 : 1);
