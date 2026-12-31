import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient, type EmailOtpType } from '@over-learn/db';
import { resolveInternalPath } from '@/lib/safe-next';
import {
  cookieOptions,
  PARENT_UNLOCK_COOKIE,
  PARENT_UNLOCK_SECONDS,
  PASSWORD_LINK_COOKIE,
  PASSWORD_LINK_SECONDS,
  seal,
} from '@/lib/signed-cookie';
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

  const success = NextResponse.redirect(new URL(next, origin));
  const failure = NextResponse.redirect(new URL('/connexion?e=auth.confirm.failed', origin));

  const client = createServerClient({
    getAll: () => request.cookies.getAll().map(({ name, value }) => ({ name, value })),
    set: (name, value, options) => {
      // Notre interface de cookies est volontairement portable (iOS et Android
      // la liront aussi) ; Next attend son propre type. La conversion est
      // faite ici, en un seul endroit.
      type NextCookieOptions = NonNullable<Parameters<typeof success.cookies.set>[2]>;
      success.cookies.set(name, value, (options ?? {}) as NextCookieOptions);
    },
  });

  const verified = code
    ? await client.auth.exchangeCodeForSession(code)
    : tokenHash && type
      ? await client.auth.verifyOtp({ token_hash: tokenHash, type })
      : null;

  if (!verified || verified.error || !verified.data.user) return failure;

  // Le lien reçu par courriel prouve l'accès à la boîte : l'espace parent n'a
  // pas à redemander le code dans la seconde qui suit.
  success.cookies.set(
    PARENT_UNLOCK_COOKIE,
    seal('ok', verified.data.user.id, PARENT_UNLOCK_SECONDS),
    cookieOptions(PARENT_UNLOCK_SECONDS),
  );

  // Lire `amr` sans revérifier la signature est juste ICI : ce jeton arrive de
  // GoTrue à l'instant, par notre propre appel, et non du navigateur.
  const opensPassword = code
    ? sessionMethods(verified.data.session?.access_token).some((name) => PASSWORD_LINKS.has(name))
    : PASSWORD_LINKS.has(type ?? '');

  if (opensPassword) {
    success.cookies.set(
      PASSWORD_LINK_COOKIE,
      sealPasswordLink(verified.data.user.id),
      cookieOptions(PASSWORD_LINK_SECONDS),
    );
  }

  return success;
}
