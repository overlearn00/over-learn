import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { expect, test } from '@playwright/test';

/**
 * LES EN-TÊTES DE SÉCURITÉ (ADR 0095). Lus sur de vraies réponses, et non dans
 * la configuration : c'est le serveur qui les envoie ou non.
 */

const PATHS = ['/', '/connexion', '/mentions/cgu', '/api/stripe/webhook', '/page-qui-nexiste-pas'];

for (const path of PATHS) {
  test(`les en-têtes de sécurité accompagnent ${path}`, async ({ request }) => {
    const headers = (await request.get(path, { maxRedirects: 0 })).headers();

    const policy = headers['content-security-policy'] ?? '';
    expect(policy).toContain("frame-ancestors 'none'");
    expect(policy).toContain("base-uri 'self'");
    expect(policy).toContain("object-src 'none'");
    // Sans Stripe ici, le paiement s'arrêterait sur un navigateur sans JavaScript.
    expect(policy).toContain(
      "form-action 'self' https://checkout.stripe.com https://billing.stripe.com",
    );

    expect(headers['x-frame-options']).toBe('DENY');
    expect(headers['x-content-type-options']).toBe('nosniff');
    expect(headers['referrer-policy']).toBe('strict-origin-when-cross-origin');
    expect(headers['permissions-policy']).toContain('camera=()');
  });
}

test('une redirection du proxy les porte aussi', async ({ request }) => {
  const response = await request.get('/espace-parent', { maxRedirects: 0 });
  expect(response.status()).toBe(307);
  expect(response.headers()['x-frame-options']).toBe('DENY');
});

test("le site ne s'affiche pas dans le cadre d'un autre", async ({ page }) => {
  const other = createServer((_, response) => {
    response.setHeader('content-type', 'text/html');
    response.end('<iframe src="http://127.0.0.1:3000/connexion"></iframe>');
  });
  await new Promise<void>((resolve) => other.listen(0, '127.0.0.1', resolve));
  try {
    const refused = page.waitForEvent('console', (message) =>
      message.text().includes('frame-ancestors'),
    );
    await page.goto(`http://127.0.0.1:${(other.address() as AddressInfo).port}/`);
    await refused;
    await expect(
      page.frameLocator('iframe').getByRole('button', { name: 'Se connecter' }),
    ).toHaveCount(0);
  } finally {
    other.close();
  }
});

test('aucune page publique ne se heurte à la politique', async ({ page }) => {
  const violations: string[] = [];
  page.on('console', (message) => {
    if (message.text().includes('Content Security Policy')) violations.push(message.text());
  });
  for (const path of ['/', '/connexion', '/inscription', '/mentions/cgu']) {
    await page.goto(path, { waitUntil: 'networkidle' });
  }
  expect(violations).toEqual([]);
});
