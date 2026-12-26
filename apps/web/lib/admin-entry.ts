import 'server-only';
import { createTokenClient, type SupabaseClient } from '@over-learn/db';
import { refusal, type Outcome } from '@/lib/admin-outcome';
import { stripeIsConfigured } from '@/lib/env';
import { alignPlanWithStripe, PLAN_CODE, readPlanStates, type PlanState } from '@/lib/plan-stripe';
import { readAllPlans } from '@/lib/plans';
import { inviteStaff, isStaffRole, type StaffRole } from '@/lib/staff-invitation';
import {
  createTestFamily,
  MAX_TEST_CHILDREN,
  type TestChild,
  type TestFamily,
} from '@/lib/test-family';

/**
 * LES QUATRE POINTS D'ENTRÉE DES APPLICATIONS (ADR 0093).
 *
 * Trois gestes de l'administration exigent une clé secrète, et une lecture aussi :
 * l'état des formules chez Stripe. Cette clé n'entre jamais dans une application.
 * Les applications les demandent donc au site.
 * Tout le reste va droit à la base, et n'a RIEN à faire ici.
 *
 * QUI PEUT APPELER, dans cet ordre :
 *
 *   1. `Authorization: Bearer <jeton>`, et rien d'autre. Aucun cookie n'est lu :
 *      un navigateur connecté qu'un autre site ferait appeler n'a donc aucun
 *      droit, et il n'y a pas de requête intersites à craindre ;
 *   2. le jeton est validé par le SERVEUR d'authentification, pas seulement
 *      décodé : une session fermée ou expirée est refusée ;
 *   3. la BASE dit si c'est un administrateur au second facteur (`is_staff`), à
 *      travers un client lié à ce jeton.
 *
 * Le corps n'est lu qu'ensuite, et les clés secrètes ne sont touchées qu'après :
 * les fabriques `createServiceClient` et `getStripe` ne sont appelées que par le
 * geste lui-même.
 *
 * Le verrou du mode enfant n'est pas vérifié ici : c'est l'état d'un appareil,
 * et l'application le tient avant de montrer l'administration (ADR 0092).
 */

/** Trois enfants et leurs prénoms tiennent largement dedans. */
const MAX_BODY_BYTES = 4096;
/** Un jeton d'équipe pèse environ un kilo-octet. */
const MAX_TOKEN_LENGTH = 8192;
/** Ce que répond le service d'authentification à un jeton qui ne vaut rien. */
const REFUSED_SESSION = new Set([400, 401, 403, 404]);
const BEARER = /^Bearer ([\w.~+/-]+=*)$/iu;

const MAX_EMAIL_LENGTH = 254;
const EMAIL = /^[^\s@]+@[^\s@]+$/u;
/** Au-delà, bcrypt ignorerait la fin du mot de passe. */
const MAX_PASSWORD_BYTES = 72;
const PIN = /^\d{4,6}$/u;
const MAX_NAME_LENGTH = 80;
const MAX_CODE_LENGTH = 64;

type Body = Record<string, unknown>;
type TokenClient = (token: string) => SupabaseClient;
/** Un geste rend une phrase ; une lecture rend des données, telles quelles. */
type Answer = Outcome | { data: object };

function reply(outcome: Answer): Response {
  const headers = { 'cache-control': 'no-store' };
  if ('data' in outcome) return Response.json(outcome.data, { headers });
  return 'ok' in outcome
    ? Response.json({ ok: outcome.ok }, { headers })
    : Response.json({ error: outcome.error }, { status: outcome.status, headers });
}

/** Le client de l'administrateur qui appelle, ou le refus. */
async function authorize(
  request: Request,
  tokenClient: TokenClient,
): Promise<{ client: SupabaseClient } | { refused: Outcome }> {
  const header = request.headers.get('authorization') ?? '';
  const token = header.length <= MAX_TOKEN_LENGTH ? BEARER.exec(header)?.[1] : undefined;
  if (!token) return { refused: refusal('error.OL004', 401) };

  const client = tokenClient(token);
  const { data, error } = await client.auth.getUser(token);
  if (error || !data.user) {
    // Un service d'authentification en panne n'est pas une session refusée :
    // l'application ne doit pas déconnecter la personne pour cela.
    const refused = error === null || REFUSED_SESSION.has(error.status ?? 0);
    return { refused: refused ? refusal('error.OL004', 401) : refusal('error.generic') };
  }

  const { data: isAdmin, error: roleError } = await client.rpc('is_staff', { p_roles: ['admin'] });
  if (roleError) return { refused: refusal('error.generic') };
  return isAdmin === true ? { client } : { refused: refusal('error.OL032') };
}

/** Le corps JSON, ou `null` : trop long, illisible, ou autre chose qu'un objet. */
async function readBody(request: Request): Promise<Body | null> {
  const reader = request.body?.getReader();
  if (!reader) return null;

  const decoder = new TextDecoder('utf-8', { fatal: true });
  let size = 0;
  let text = '';
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      // Compté au fil de l'eau : la longueur annoncée peut manquer ou mentir.
      size += value.byteLength;
      if (size > MAX_BODY_BYTES) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    const parsed: unknown = JSON.parse(text + decoder.decode());
    return typeof parsed === 'object' && parsed !== null && !Array.isArray(parsed)
      ? (parsed as Body)
      : null;
  } catch {
    return null;
  }
}

/**
 * Un point d'entrée : l'accès, puis le corps, puis le geste.
 *
 * `parse` rend une valeur ou un refus ; `run` ne reçoit donc que du vérifié.
 */
export function adminEntry<Input extends object>(
  parse: (body: Body) => Input | Outcome,
  run: (client: SupabaseClient, input: Input) => Promise<Answer>,
  tokenClient: TokenClient = createTokenClient,
): (request: Request) => Promise<Response> {
  return async (request) => {
    try {
      const access = await authorize(request, tokenClient);
      if ('refused' in access) return reply(access.refused);

      const body = await readBody(request);
      if (!body) return reply(refusal('error.generic', 400));

      const input = parse(body);
      if (isOutcome(input)) return reply(input);
      return reply(await run(access.client, input));
    } catch (cause) {
      // Le type de l'erreur, jamais son message : il peut citer une adresse.
      console.error('[api/admin] échec inattendu', cause instanceof Error ? cause.name : '');
      return reply(refusal('error.generic'));
    }
  };
}

function isOutcome(value: object): value is Outcome {
  return 'error' in value || 'ok' in value;
}

/** Un texte non vide, sans espaces autour, ou `null`. */
function readText(value: unknown, max: number): string | null {
  if (typeof value !== 'string') return null;
  const text = value.trim();
  return text.length > 0 && text.length <= max ? text : null;
}

function readEmail(value: unknown): string | null {
  const email = readText(value, MAX_EMAIL_LENGTH);
  return email && EMAIL.test(email) ? email : null;
}

const INVALID = refusal('error.generic', 400);

// ------------------------------------------------------------- les trois gestes
export function parseInvitation(body: Body): { email: string; role: StaffRole } | Outcome {
  const email = readEmail(body.email);
  if (!email) return refusal('auth.error.invalidEmail');
  return isStaffRole(body.role) ? { email, role: body.role } : INVALID;
}

export function parseTestFamily(body: Body): TestFamily | Outcome {
  const displayName = readText(body.display_name, MAX_NAME_LENGTH);
  const email = readEmail(body.email);
  const { password, pin, children } = body;

  if (!email) return refusal('auth.error.invalidEmail');
  if (!displayName) return INVALID;
  // Le mot de passe n'est pas nettoyé : une espace en fait partie.
  if (typeof password !== 'string' || password.length === 0) return INVALID;
  if (new TextEncoder().encode(password).length > MAX_PASSWORD_BYTES) return INVALID;
  if (typeof pin !== 'string' || !PIN.test(pin)) return INVALID;

  if (!Array.isArray(children)) return INVALID;
  if (children.length === 0) return refusal('admin.simulation.noChild');
  if (children.length > MAX_TEST_CHILDREN) return INVALID;

  const rows: TestChild[] = [];
  for (const child of children as unknown[]) {
    const { first_name, level_code } = (child ?? {}) as Body;
    const firstName = readText(first_name, MAX_NAME_LENGTH);
    const levelCode = readText(level_code, MAX_CODE_LENGTH);
    if (!firstName || !levelCode) return INVALID;
    rows.push({ first_name: firstName, level_code: levelCode });
  }

  return { displayName, email, password, pin, children: rows };
}

export function parsePlan(body: Body): { code: string } | Outcome {
  const code = readText(body.code, MAX_CODE_LENGTH);
  return code && PLAN_CODE.test(code) ? { code } : INVALID;
}

export async function alignPlan(
  client: SupabaseClient,
  { code }: { code: string },
  align: typeof alignPlanWithStripe = alignPlanWithStripe,
): Promise<Outcome> {
  const key = await align(client, code);
  // La page dit « aucun prix créé » d'une formule qu'elle vient d'enregistrer.
  // Ici on n'a demandé QUE l'alignement : ne pas l'avoir fait est un refus.
  if (key === 'admin.plans.stripe.skipped') return refusal(key, 409);
  if (key === 'admin.plans.stripe.failed') return refusal(key, 502);
  return { ok: key };
}

export interface PlanStates {
  /** Stripe est-il configuré sur le site ? Sinon, le bouton « resynchroniser » se cache. */
  stripe: boolean;
  /** L'état de chaque formule, par code. */
  plans: Record<string, PlanState>;
}

/** Lecture seule. Ni clé, ni objet Stripe, ni montant : seulement les états. */
export async function planStates(
  client: SupabaseClient,
  configured: () => boolean = stripeIsConfigured,
  readStates: typeof readPlanStates = readPlanStates,
): Promise<Outcome | { data: PlanStates }> {
  const plans = await readAllPlans(client);
  if (!plans) return refusal('error.generic');
  const states = await readStates(plans);
  return { data: { stripe: configured(), plans: Object.fromEntries(states) } };
}

export const invitationEntry = adminEntry(parseInvitation, (client, input) =>
  inviteStaff(client, input),
);
export const testFamilyEntry = adminEntry(parseTestFamily, (client, input) =>
  createTestFamily(client, input),
);
export const planEntry = adminEntry(parsePlan, (client, input) => alignPlan(client, input));
export const planStatesEntry = adminEntry(
  () => ({}),
  (client) => planStates(client),
);
