import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient, type EmailOtpType } from '@over-learn/db';
import { resolveInternalPath } from '@/lib/safe-next';
import {
  cookieOptions,
  PARENT_UNLOCK_COOKIE,
  PARENT_UNLOCK_SECONDS,
  PASSWORD_LINK_COOKIE,
  PASSWORD_LINK_SECONDS,
  PENDING_LINK_COOKIE,
  seal,
} from '@/lib/signed-cookie';
import {
  CONFIRM_LINK_PATH,
  linkFingerprint,
  pendingLinkCookieOptions,
  readPendingLink,
  sealPendingLink,
} from '@/lib/pending-link';
import { sealPasswordLink } from '@/lib/session';

/**
 * Retour des liens envoyés par courriel : confirmation d'adresse et
 * réinitialisation de mot de passe.
 *
 * Deux formes de lien existent selon la configuration de Supabase, et on
 * accepte les deux plutôt que de dépendre d'un modèle de courriel précis :
 *  - `?code=…`        : flux PKCE, on échange le code contre une session ;
 *  - `?token_hash=…`  : lien de vérification classique.
 *
 * DEUXIÈME POINT DÉLICAT : l'hôte de la redirection est lu dans l'en-tête
 * `host` et non dans `request.url`. Next normalise cette URL en
 * « localhost », alors que le navigateur, lui, est sur « 127.0.0.1 » : ce sont
 * deux hôtes différents pour les cookies. La session était donc posée sur un
 * hôte et relue sur l'autre — c'est-à-dire perdue, silencieusement.
 *
 * POINT DÉLICAT : les cookies de session sont écrits SUR LA RÉPONSE, pas via
 * `cookies()`. Dans un gestionnaire de route qui construit lui-même sa
 * redirection, les cookies posés par `cookies()` ne partent pas avec cette
 * réponse : la session était échangée côté serveur, puis perdue, et le
 * visiteur retombait sur l'écran de connexion sans message d'erreur. On
 * attache donc l'adaptateur de cookies directement à la réponse.
 *
 * TROISIÈME POINT : CE LIEN OUVRE-T-IL LE COMPTE DE LA PERSONNE QUI LE SUIT ?
 * (ADR 0096.) Il n'entre sans question que dans deux cas :
 *  - le compte est déjà celui de la session ouverte ici ;
 *  - c'est un lien `code`, et aucun autre compte n'est ouvert : le code ne
 *    s'échange que dans le navigateur qui a fait la demande.
 * Sinon, rien n'est posé ni remplacé : `/auth/confirmer` montre l'adresse du
 * compte, et attend une réponse.
 */
/**
 * Origine réelle de la requête, telle que le NAVIGATEUR la voit.
 * Derrière un proxy (Vercel), `x-forwarded-*` fait foi.
 */
function browserOrigin(request: NextRequest, fallback: string): string {
  const host = request.headers.get('x-forwarded-host') ?? request.headers.get('host');
  if (!host) return fallback;
  const proto = request.headers.get('x-forwarded-proto') ?? 'http';
  return `${proto}://${host}`;
}

/**
 * LE LIEN VÉRIFIÉ DONNE-T-IL LE DROIT DE CHOISIR UN MOT DE PASSE ?
 *
 * La réponse vient de GoTrue, jamais de `next`, que n'importe qui écrit dans
 * l'adresse :
 *  - `token_hash` : GoTrue n'accepte un jeton que sous le type pour lequel il
 *    l'a émis. Un `type` changé à la main fait échouer la vérification ;
 *  - `code` : l'adresse ne dit pas d'où vient le code, mais la session que
 *    GoTrue rend en échange le dit, dans `amr`.
 *
 * L'invitation compte autant que la réinitialisation : la personne invitée dans
 * l'équipe choisit là son premier mot de passe.
 */
const PASSWORD_LINKS = new Set(['recovery', 'invite']);

function sessionMethods(accessToken: string | undefined): string[] {
  try {
    const payload = JSON.parse(
      Buffer.from(accessToken?.split('.')[1] ?? '', 'base64url').toString('utf8'),
    ) as { amr?: { method?: string }[] };
    return (payload.amr ?? []).map(({ method }) => method ?? '');
  } catch {
    return [];
  }
}

type CookieWrite = [name: string, value: string, options?: Record<string, unknown> | undefined];

/** La session elle-même, entière ou découpée — pas le secret du flux `code`. */
const SESSION_COOKIE = /^sb-.+-auth-token(\.\d+)?$/u;

export async function GET(request: NextRequest): Promise<NextResponse> {
  const url = new URL(request.url);
  const origin = browserOrigin(request, url.origin);
  const code = url.searchParams.get('code');
  const tokenHash = url.searchParams.get('token_hash');
  const type = url.searchParams.get('type') as EmailOtpType | null;

  // Destination : UNIQUEMENT un chemin de notre site. Accepter une URL
  // étrangère ferait de cette page une redirection ouverte, donc un outil de
  // hameçonnage prêt à l'emploi. La destination est résolue contre l'origine
  // RÉELLE de la requête, celle vers laquelle on va rediriger.
  const next = resolveInternalPath(url.searchParams.get('next'), origin, '/apres-connexion');

  // Un lien ne se vérifie qu'une fois. Rouvert pendant que l'écran attend encore
  // la réponse, il ramène donc à cet écran, et non à une erreur.
  const source = linkFingerprint(code ?? tokenHash ?? '');
  if ((await readPendingLink())?.source === source) {
    return NextResponse.redirect(new URL(CONFIRM_LINK_PATH, origin));
  }

  // Deux clients, deux boîtes à cookies. Lire la session ouverte peut la
  // renouveler, et ce renouvellement doit partir dans TOUS les cas : perdu, il
  // déconnecterait la personne qui refuse. Ce que le lien écrit, lui, ne part
  // que si l'on entre. Le client du lien ne voit donc pas la session ouverte.
  const jar = request.cookies.getAll().map(({ name, value }) => ({ name, value }));
  const kept: CookieWrite[] = [];
  const opened: CookieWrite[] = [];

  const current = await createServerClient({
    getAll: () => jar,
    set: (...write) => kept.push(write),
  }).auth.getUser();
  const currentUserId = current.data.user?.id ?? null;
  // Une panne n'est pas une absence de session : dans le doute, on demande.
  const { error } = current;
  const nobodyIsSignedIn =
    error !== null && error.status !== undefined && error.status >= 400 && error.status < 500;

  const client = createServerClient({
    getAll: () => jar.filter(({ name }) => !SESSION_COOKIE.test(name)),
    set: (...write) => opened.push(write),
  });

  const respond = (path: string, ...lists: CookieWrite[][]): NextResponse => {
    const response = NextResponse.redirect(new URL(path, origin));
    // Notre interface de cookies est volontairement portable (iOS et Android
    // la liront aussi) ; Next attend son propre type. La conversion est
    // faite ici, en un seul endroit.
    type NextCookieOptions = NonNullable<Parameters<typeof response.cookies.set>[2]>;
    for (const [name, value, options] of lists.flat()) {
      response.cookies.set(name, value, (options ?? {}) as NextCookieOptions);
    }
    return response;
  };

  const verified = code
    ? await client.auth.exchangeCodeForSession(code)
    : tokenHash && type
      ? await client.auth.verifyOtp({ token_hash: tokenHash, type })
      : null;

  const user = verified?.data.user;
  const session = verified?.data.session;
  if (!verified || verified.error || !user || !session) {
    return respond('/connexion?e=auth.confirm.failed', kept);
  }

  // Lire `amr` sans revérifier la signature est juste ICI : ce jeton arrive de
  // GoTrue à l'instant, par notre propre appel, et non du navigateur.
  const opensPassword = code
    ? sessionMethods(session.access_token).some((name) => PASSWORD_LINKS.has(name))
    : PASSWORD_LINKS.has(type ?? '');

  if (currentUserId !== user.id && !(code && nobodyIsSignedIn)) {
    const response = respond(CONFIRM_LINK_PATH, kept);
    response.cookies.set(
      PENDING_LINK_COOKIE,
      sealPendingLink({
        source,
        userId: user.id,
        email: user.email ?? '',
        refreshToken: session.refresh_token,
        opensPassword,
        next,
      }),
      pendingLinkCookieOptions(),
    );
    return response;
  }

  // Une session s'écrit en un ou plusieurs morceaux : ceux de la précédente que
  // la nouvelle ne réécrit pas doivent disparaître, sinon ils s'y mélangent.
  const stale = jar
    .filter(({ name }) => SESSION_COOKIE.test(name))
    .map(({ name }): CookieWrite => [name, '', { path: '/', maxAge: 0 }]);
  const success = respond(next, stale, opened);

  // Le lien reçu par courriel prouve l'accès à la boîte : l'espace parent n'a
  // pas à redemander le code dans la seconde qui suit.
  success.cookies.set(
    PARENT_UNLOCK_COOKIE,
    seal('ok', user.id, PARENT_UNLOCK_SECONDS),
    cookieOptions(PARENT_UNLOCK_SECONDS),
  );

  if (opensPassword) {
    success.cookies.set(
      PASSWORD_LINK_COOKIE,
      sealPasswordLink(user.id),
      cookieOptions(PASSWORD_LINK_SECONDS),
    );
  }

  return success;
}
