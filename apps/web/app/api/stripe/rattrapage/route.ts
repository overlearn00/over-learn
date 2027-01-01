import { createHash, timingSafeEqual } from 'node:crypto';
import { createServiceClient } from '@over-learn/db';
import { cronSecret } from '@/lib/env';
import { getStripe } from '@/lib/stripe';
import { checkContracts, settleCancellations } from '@/lib/subscription';

/**
 * LE RATTRAPAGE, appelé par une tâche planifiée (ADR 0098).
 *
 * Une application supprime un compte directement en base : le site ne le sait pas. La
 * base a noté la résiliation à faire ; cette adresse la fait. Elle exige la clé secrète
 * de Stripe, seule raison d'un point d'entrée ici (ADR 0093).
 *
 * Elle relit aussi chez Stripe les contrats qui n'ont pas donné de nouvelles : un
 * événement peut se perdre, et l'accès suivrait alors un état ancien (ADR 0099).
 *
 * `GET` et `Authorization: Bearer` : la forme qu'emploie Vercel.
 */
export const dynamic = 'force-dynamic';
export const maxDuration = 60;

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
    const service = createServiceClient();
    // L'argent d'abord : une résiliation en attente passe avant une relecture.
    const cancellations = await settleCancellations(stripe, service);
    const contracts = await checkContracts(stripe, service);
    // Un échec se voit dans le tableau de bord de la tâche, pas seulement au journal.
    const status = cancellations.failed || contracts.failed ? 500 : 200;
    return Response.json({ cancellations, contracts }, { status, headers });
  } catch {
    return new Response('failed', { status: 500, headers });
  }
}
