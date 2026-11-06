import { expect, test } from '@playwright/test';
import { cookieSecret } from '../lib/env';

/**
 * Le secret qui signe le verrou parental et le choix du profil enfant.
 *
 * En production il est obligatoire et long ; en développement, la clé secrète
 * Supabase sert encore de repli pour qu'une base locale neuve démarre sans
 * réglage. Ces règles se vérifient sans navigateur : on manipule
 * l'environnement du processus de test, et on le remet comme on l'a trouvé.
 */

const ENVIRONMENT = ['NODE_ENV', 'OVERLEARN_COOKIE_SECRET', 'SUPABASE_SECRET_KEY'] as const;

function withEnvironment(
  values: Partial<Record<(typeof ENVIRONMENT)[number], string | undefined>>,
) {
  const saved = new Map<string, string | undefined>();
  for (const name of ENVIRONMENT) saved.set(name, process.env[name]);

  for (const [name, value] of Object.entries(values)) {
    if (value === undefined) delete process.env[name];
    else process.env[name] = value;
  }

  return () => {
    for (const [name, value] of saved) {
      if (value === undefined) delete process.env[name];
      else process.env[name] = value;
    }
  };
}

const LONG_ENOUGH = 'a'.repeat(32);

test('en production, un secret dédié est obligatoire', () => {
  const restore = withEnvironment({
    NODE_ENV: 'production',
    OVERLEARN_COOKIE_SECRET: undefined,
    SUPABASE_SECRET_KEY: 'sb_secret_quelque_chose_de_long_mais_hors_sujet',
  });
  try {
    // La clé Supabase est présente : elle ne doit PAS servir de repli ici.
    expect(() => cookieSecret()).toThrow(/OVERLEARN_COOKIE_SECRET/);
  } finally {
    restore();
  }
});

test('en production, un secret trop court est refusé', () => {
  const restore = withEnvironment({
    NODE_ENV: 'production',
    OVERLEARN_COOKIE_SECRET: 'trop-court',
  });
  try {
    expect(() => cookieSecret()).toThrow(/32/);
  } finally {
    restore();
  }
});

test('en production, un secret de 32 octets ou plus est accepté', () => {
  const restore = withEnvironment({
    NODE_ENV: 'production',
    OVERLEARN_COOKIE_SECRET: LONG_ENOUGH,
  });
  try {
    expect(cookieSecret()).toBe(LONG_ENOUGH);
  } finally {
    restore();
  }
});

test('en développement, la clé Supabase reste un repli', () => {
  const restore = withEnvironment({
    NODE_ENV: 'development',
    OVERLEARN_COOKIE_SECRET: undefined,
    SUPABASE_SECRET_KEY: 'cle-locale',
  });
  try {
    expect(cookieSecret()).toBe('cle-locale');
  } finally {
    restore();
  }
});
