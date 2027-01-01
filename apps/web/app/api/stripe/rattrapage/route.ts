import { createHash, timingSafeEqual } from 'node:crypto';
import { createServiceClient } from '@over-learn/db';
import { cronSecret } from '@/lib/env';
import { getStripe } from '@/lib/stripe';
import { settleCancellations } from '@/lib/subscription';

/**
 * LE RATTRAPAGE, appelé par une tâche planifiée (ADR 0098).
 *
 * Une application supprime un compte directement en base : le site ne le sait pas. La
 * base a noté la résiliation à faire ; cette adresse la fait. Elle exige la clé secrète
 * de Stripe, seule raison d'un point d'entrée ici (ADR 0093).
 *
 * `GET` et `Authorization: Bearer` : la forme qu'emploie Vercel.
 */
export const dynamic = 'force-dynamic';

const LIMIT = 20;

/** Comparé par empreinte : même longueur, même durée, quelle que soit la réponse. */
function matches(given: string, expected: string): boolean {
  const digest = (value: string) => createHash('sha256').update(value).digest();
  return timingSafeEqual(digest(given), digest(expected));
}

export async function GET(request: Request): Promise<Response> {
  const headers = { 'cache-control': 'no-store' };
  const secret = cronSecret();
  const stripe = getStripe();
  if (!secret || !stripe) return new Response('not configured', { status: 503, headers });

  if (!matches(request.headers.get('authorization') ?? '', `Bearer ${secret}`)) {
    return new Response('unauthorized', { status: 401, headers });
  }

  try {
    const cancellations = await settleCancellations(stripe, createServiceClient(), LIMIT);
    // Un échec se voit dans le tableau de bord de la tâche, pas seulement au journal.
    return Response.json({ cancellations }, { status: cancellations.failed ? 500 : 200, headers });
  } catch {
    return new Response('failed', { status: 500, headers });
  }
}
